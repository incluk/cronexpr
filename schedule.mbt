///|
/// Returns all trigger times within the inclusive window `[start, end]`,
/// capped at `limit` entries (default 1000) to prevent unbounded allocations.
pub fn CronExpr::between(
  self : CronExpr,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 1000,
) -> Array[DateTime] {
  let result : Array[DateTime] = []
  if limit <= 0 || start > end {
    return result
  }
  if self.matches(start) {
    result.push(start)
  }
  let mut cursor = start
  while result.length() < limit {
    match self.next(cursor) {
      Some(dt) => {
        if dt > end {
          break
        }
        result.push(dt)
        cursor = dt
      }
      None => break
    }
  }
  result
}

///|
/// Counts how many times this expression fires within `[start, end]` (up to `limit`).
pub fn CronExpr::count_between(
  self : CronExpr,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 10000,
) -> Int32 {
  self.between(start, end, limit~).length()
}

///|
/// Returns the number of seconds from `now` until the next trigger strictly after `now`.
pub fn CronExpr::time_until_next(self : CronExpr, now : DateTime) -> Int64? {
  match self.next(now) {
    Some(next_dt) => Some(next_dt.diff_seconds(now))
    None => None
  }
}

///|
/// Estimates the average interval (in seconds) between consecutive triggers
/// over `samples` intervals starting from `from`.
pub fn CronExpr::avg_interval_seconds(
  self : CronExpr,
  from : DateTime,
  samples~ : Int32 = 10,
) -> Int64? {
  if samples <= 0 {
    return None
  }
  let runs = self.next_n(from, samples + 1)
  if runs.length() < 2 {
    return None
  }
  let total = runs[runs.length() - 1].diff_seconds(runs[0])
  Some(total / (runs.length() - 1).to_int64())
}

///|
/// A named job registered in a `Scheduler`.
#derive(Eq, Debug)
pub struct ScheduledJob {
  name : String
  expr : CronExpr
  mut enabled : Bool
}

///|
/// A single firing event in a multi-job schedule timeline.
#derive(Eq, Debug)
pub struct ScheduledEvent {
  at : DateTime
  job_name : String
}

///|
pub impl Show for ScheduledEvent with fn output(self, logger) {
  logger.write_string("\{self.at} [\{self.job_name}]")
}

///|
/// A collision where two or more jobs trigger at the exact same timestamp.
#derive(Eq, Debug)
pub struct ScheduleConflict {
  at : DateTime
  jobs : Array[String]
}

///|
pub impl Show for ScheduleConflict with fn output(self, logger) {
  logger.write_string("\{self.at} -> [" + join_strings(self.jobs, ", ") + "]")
}

///|
/// In-memory multi-job Cron scheduler supporting timeline simulation,
/// next-due queries, and thundering-herd conflict detection.
pub struct Scheduler {
  jobs : Array[ScheduledJob]
}

///|
/// Creates an empty `Scheduler`.
pub fn Scheduler::new() -> Scheduler {
  { jobs: [], }
}

///|
/// Adds a named Cron job to the scheduler. Returns `Err(DuplicateJob)` if the name exists.
pub fn Scheduler::add_job(
  self : Scheduler,
  name : String,
  cron_expr : String,
  enabled~ : Bool = true,
) -> Result[Unit, CronError] {
  for j in self.jobs {
    if j.name == name {
      return Err(DuplicateJob(name))
    }
  }
  match parse(cron_expr) {
    Ok(expr) => {
      self.jobs.push({ name, expr, enabled, })
      Ok(())
    }
    Err(e) => Err(e)
  }
}

///|
/// Enables or disables a registered job by name. Returns true if found.
pub fn Scheduler::set_enabled(
  self : Scheduler,
  name : String,
  enabled : Bool,
) -> Bool {
  for j in self.jobs {
    if j.name == name {
      j.enabled = enabled
      return true
    }
  }
  false
}

///|
/// Removes a registered job by name. Returns true if removed.
pub fn Scheduler::remove_job(self : Scheduler, name : String) -> Bool {
  let mut idx = -1
  for i = 0; i < self.jobs.length(); i = i + 1 {
    if self.jobs[i].name == name {
      idx = i
      break
    }
  }
  if idx < 0 {
    return false
  }
  let _ = self.jobs.remove(idx)
  true
}

///|
/// Returns the number of registered jobs.
pub fn Scheduler::job_count(self : Scheduler) -> Int32 {
  self.jobs.length()
}

///|
/// Finds the earliest upcoming trigger timestamp strictly after `after`
/// across all enabled jobs, returning all jobs due at that exact timestamp.
pub fn Scheduler::next_due(
  self : Scheduler,
  after : DateTime,
) -> Array[ScheduledEvent] {
  let mut earliest : DateTime? = None
  let events : Array[ScheduledEvent] = []
  for j in self.jobs {
    if !j.enabled {
      continue
    }
    match j.expr.next(after) {
      Some(dt) =>
        match earliest {
          None => {
            earliest = Some(dt)
            events.clear()
            events.push({ at: dt, job_name: j.name, })
          }
          Some(best) =>
            if dt < best {
              earliest = Some(dt)
              events.clear()
              events.push({ at: dt, job_name: j.name, })
            } else if dt == best {
              events.push({ at: dt, job_name: j.name, })
            }
        }
      None => ()
    }
  }
  events
}

///|
/// Generates a chronologically sorted execution timeline across all enabled jobs
/// within `[start, end]`, capped at `limit` events (default 500).
pub fn Scheduler::timeline(
  self : Scheduler,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 500,
) -> Array[ScheduledEvent] {
  let all : Array[ScheduledEvent] = []
  if limit <= 0 || start > end {
    return all
  }
  for j in self.jobs {
    if !j.enabled {
      continue
    }
    let runs = j.expr.between(start, end, limit~)
    for dt in runs {
      all.push({ at: dt, job_name: j.name, })
    }
  }
  all.sort_by(fn(a, b) {
    let cmp = Compare::compare(a.at, b.at)
    if cmp != 0 {
      cmp
    } else {
      a.job_name.compare(b.job_name)
    }
  })
  if all.length() > limit {
    let trimmed : Array[ScheduledEvent] = []
    for i = 0; i < limit; i = i + 1 {
      trimmed.push(all[i])
    }
    trimmed
  } else {
    all
  }
}

///|
/// Detects timestamps within `[start, end]` where 2 or more enabled jobs
/// fire at the exact same second (useful for preventing resource contention).
pub fn Scheduler::detect_conflicts(
  self : Scheduler,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 1000,
) -> Array[ScheduleConflict] {
  let events = self.timeline(start, end, limit~)
  let conflicts : Array[ScheduleConflict] = []
  let mut i = 0
  while i < events.length() {
    let ts = events[i].at
    let group : Array[String] = [events[i].job_name]
    let mut j = i + 1
    while j < events.length() && events[j].at == ts {
      group.push(events[j].job_name)
      j += 1
    }
    if group.length() >= 2 {
      conflicts.push({ at: ts, jobs: group, })
    }
    i = j
  }
  conflicts
}
