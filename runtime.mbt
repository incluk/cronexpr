///|
/// Reason why a job execution was dispatched by `CronRuntime::tick`.
#derive(Eq, Debug)
pub(all) enum RuntimeDispatchKind {
  ScheduledRun
  MisfireCatchup
  RetryAttempt(Int32)
}

///|
pub impl Show for RuntimeDispatchKind with fn output(self, logger) {
  match self {
    ScheduledRun => logger.write_string("SCHEDULED")
    MisfireCatchup => logger.write_string("MISFIRE_CATCHUP")
    RetryAttempt(n) => logger.write_string("RETRY#\{n}")
  }
}

///|
/// An execution event emitted by `CronRuntime::tick(now)`.
#derive(Eq, Debug)
pub(all) struct RuntimeDispatch {
  job_name : String
  scheduled_at : DateTime
  dispatched_at : DateTime
  kind : RuntimeDispatchKind
}

///|
pub impl Show for RuntimeDispatch with fn output(self, logger) {
  logger.write_string(
    "[\{self.kind}] \{self.job_name} (scheduled=\{self.scheduled_at}, dispatched=\{self.dispatched_at})",
  )
}

///|
/// Per-job state tracked inside `CronRuntime`.
#derive(Eq, Debug)
pub struct RuntimeJobState {
  name : String
  expr : CronExpr
  mut enabled : Bool
  misfire_policy : MisfirePolicy
  max_jitter_seconds : Int32
  retry_delays_seconds : Array[Int32]
  mut last_fired : DateTime?
  mut next_fire : DateTime?
  mut pending_retry_at : DateTime?
  mut retry_attempt : Int32
  mut total_runs : Int32
  mut total_failures : Int32
}

///|
/// Deterministic, embeddable, tick-driven Cron job execution runtime supporting:
/// - Virtual/wall-clock `tick(now)` progression
/// - `next_wakeup()` sleep-timer calculation for event loops (Wasm / JS / Native)
/// - Configurable misfire catch-up (`IgnoreMissed`, `FireOnceNow`, `FireAllMissed`)
/// - Deterministic FNV-1a jitter per job
/// - Configurable retry backoff (`report_failure` / `report_success`)
/// - Crash-safe state checkpointing (`export_snapshot` / `import_snapshot`).
pub struct CronRuntime {
  mut clock : DateTime
  jobs : Array[RuntimeJobState]
}

///|
fn compute_job_next_fire(
  expr : CronExpr,
  after : DateTime,
  job_name : String,
  max_jitter_seconds : Int32,
) -> DateTime? {
  if max_jitter_seconds > 0 {
    expr.next_with_jitter(after, max_jitter_seconds, job_name)
  } else {
    expr.next(after)
  }
}

///|
/// Creates a new `CronRuntime` anchored at `initial_clock`.
pub fn CronRuntime::new(initial_clock : DateTime) -> CronRuntime {
  { clock: initial_clock, jobs: [], }
}

///|
/// Returns the runtime's current clock timestamp.
pub fn CronRuntime::clock(self : CronRuntime) -> DateTime {
  self.clock
}

///|
/// Returns the number of registered jobs.
pub fn CronRuntime::job_count(self : CronRuntime) -> Int32 {
  self.jobs.length()
}

///|
/// Registers a managed job in the runtime and schedules its initial `next_fire` after `self.clock`.
pub fn CronRuntime::register_job(
  self : CronRuntime,
  name : String,
  cron_expr : String,
  enabled~ : Bool = true,
  misfire_policy~ : MisfirePolicy = FireOnceNow,
  max_jitter_seconds~ : Int32 = 0,
  retry_delays_seconds~ : Array[Int32] = [],
) -> Result[Unit, CronError] {
  for j in self.jobs {
    if j.name == name {
      return Err(DuplicateJob(name))
    }
  }
  let expr = match parse(cron_expr) {
    Ok(e) => e
    Err(err) => return Err(err)
  }
  let next_fire = if enabled {
    compute_job_next_fire(expr, self.clock, name, max_jitter_seconds)
  } else {
    None
  }
  self.jobs.push({
    name,
    expr,
    enabled,
    misfire_policy,
    max_jitter_seconds,
    retry_delays_seconds: retry_delays_seconds.copy(),
    last_fired: None,
    next_fire,
    pending_retry_at: None,
    retry_attempt: 0,
    total_runs: 0,
    total_failures: 0,
  })
  Ok(())
}

///|
/// Enables or disables a job and recalculates its `next_fire` from `self.clock`.
pub fn CronRuntime::set_enabled(
  self : CronRuntime,
  name : String,
  enabled : Bool,
) -> Bool {
  for j in self.jobs {
    if j.name == name {
      j.enabled = enabled
      if enabled {
        j.next_fire = compute_job_next_fire(
          j.expr,
          self.clock,
          j.name,
          j.max_jitter_seconds,
        )
      } else {
        j.next_fire = None
        j.pending_retry_at = None
      }
      return true
    }
  }
  false
}

///|
/// Returns `(total_runs, total_failures, retry_attempt)` for a registered job.
pub fn CronRuntime::job_stats(
  self : CronRuntime,
  name : String,
) -> (Int32, Int32, Int32)? {
  for j in self.jobs {
    if j.name == name {
      return Some((j.total_runs, j.total_failures, j.retry_attempt))
    }
  }
  None
}

///|
/// Computes the earliest upcoming wakeup timestamp across all enabled jobs
/// (considering both regular scheduled triggers and pending backoff retries).
pub fn CronRuntime::next_wakeup(self : CronRuntime) -> DateTime? {
  let mut earliest : DateTime? = None
  let update_min = fn(candidate : DateTime?) {
    match candidate {
      None => ()
      Some(dt) =>
        match earliest {
          None => earliest = Some(dt)
          Some(best) => if dt < best { earliest = Some(dt) }
        }
    }
  }
  for j in self.jobs {
    if !j.enabled {
      continue
    }
    update_min(j.next_fire)
    update_min(j.pending_retry_at)
  }
  earliest
}

///|
/// Advances the runtime clock to `now` and returns all due dispatches in chronological order.
pub fn CronRuntime::tick(
  self : CronRuntime,
  now : DateTime,
) -> Array[RuntimeDispatch] {
  let dispatches : Array[RuntimeDispatch] = []
  if now < self.clock {
    return dispatches
  }
  for j in self.jobs {
    if !j.enabled {
      continue
    }
    // 1. Check pending retry first
    match j.pending_retry_at {
      Some(retry_dt) if retry_dt <= now => {
        j.pending_retry_at = None
        j.total_runs += 1
        dispatches.push({
          job_name: j.name,
          scheduled_at: retry_dt,
          dispatched_at: now,
          kind: RetryAttempt(j.retry_attempt),
        })
      }
      _ => ()
    }
    // 2. Check scheduled run & misfires
    match j.next_fire {
      Some(due_dt) if due_dt <= now => {
        // Collect all raw due triggers in [due_dt, now]
        let due_list : Array[DateTime] = [due_dt]
        let mut cursor = due_dt
        while due_list.length() < 100 {
          match
            compute_job_next_fire(j.expr, cursor, j.name, j.max_jitter_seconds) {
            Some(nxt) if nxt <= now => {
              due_list.push(nxt)
              cursor = nxt
            }
            _ => break
          }
        }
        if due_list.length() == 1 {
          j.last_fired = Some(due_dt)
          j.total_runs += 1
          dispatches.push({
            job_name: j.name,
            scheduled_at: due_dt,
            dispatched_at: now,
            kind: ScheduledRun,
          })
        } else {
          // Multiple runs became due before this tick => apply MisfirePolicy
          match j.misfire_policy {
            IgnoreMissed => ()
            FireOnceNow => {
              let latest_due = due_list[due_list.length() - 1]
              j.last_fired = Some(now)
              j.total_runs += 1
              dispatches.push({
                job_name: j.name,
                scheduled_at: latest_due,
                dispatched_at: now,
                kind: MisfireCatchup,
              })
            }
            FireAllMissed =>
              for idx = 0; idx < due_list.length(); idx = idx + 1 {
                let d = due_list[idx]
                j.last_fired = Some(d)
                j.total_runs += 1
                let kind = if idx == 0 { ScheduledRun } else { MisfireCatchup }
                dispatches.push({
                  job_name: j.name,
                  scheduled_at: d,
                  dispatched_at: now,
                  kind,
                })
              }
          }
        }
        j.next_fire = compute_job_next_fire(
          j.expr,
          now,
          j.name,
          j.max_jitter_seconds,
        )
      }
      _ => ()
    }
  }
  self.clock = now
  dispatches.sort_by(fn(a, b) {
    let cmp = Compare::compare(a.scheduled_at, b.scheduled_at)
    if cmp != 0 {
      cmp
    } else {
      a.job_name.compare(b.job_name)
    }
  })
  dispatches
}

///|
/// Records a successful job execution, clearing any retry backoff state.
pub fn CronRuntime::report_success(
  self : CronRuntime,
  job_name : String,
) -> Bool {
  for j in self.jobs {
    if j.name == job_name {
      j.retry_attempt = 0
      j.pending_retry_at = None
      return true
    }
  }
  false
}

///|
/// Records a failed job execution at `failed_at` and schedules the next retry
/// according to the job's `retry_delays_seconds` backoff table.
/// Returns `Some(retry_at)` if a retry was scheduled, or `None` if retries are exhausted.
pub fn CronRuntime::report_failure(
  self : CronRuntime,
  job_name : String,
  failed_at : DateTime,
) -> DateTime? {
  for j in self.jobs {
    if j.name == job_name {
      j.total_failures += 1
      if j.retry_attempt < j.retry_delays_seconds.length() {
        let delay = j.retry_delays_seconds[j.retry_attempt]
        j.retry_attempt += 1
        match failed_at.add_seconds(delay.to_int64()) {
          Ok(retry_at) => {
            j.pending_retry_at = Some(retry_at)
            return Some(retry_at)
          }
          Err(_) => return None
        }
      }
      j.pending_retry_at = None
      return None
    }
  }
  None
}

///|
fn encode_opt_dt(opt : DateTime?) -> String {
  match opt {
    Some(d) => d.format()
    None => "-"
  }
}

///|
fn decode_opt_dt(s : String) -> Result[DateTime?, CronError] {
  if s == "-" || s.length() == 0 {
    Ok(None)
  } else {
    match DateTime::parse_iso8601(s) {
      Ok(d) => Ok(Some(d))
      Err(e) => Err(e)
    }
  }
}

///|
fn encode_misfire_policy(p : MisfirePolicy) -> String {
  match p {
    IgnoreMissed => "IGNORE"
    FireOnceNow => "ONCE"
    FireAllMissed => "ALL"
  }
}

///|
fn decode_misfire_policy(s : String) -> Result[MisfirePolicy, CronError] {
  match s {
    "IGNORE" => Ok(IgnoreMissed)
    "ONCE" => Ok(FireOnceNow)
    "ALL" => Ok(FireAllMissed)
    _ => Err(InvalidFieldValue("snapshot", "unknown misfire policy '\{s}'"))
  }
}

///|
/// Serializes the full `CronRuntime` state (clock, jobs, counters, retry state, and schedules)
/// into a deterministic tab-separated checkpoint string for crash-safe persistence.
pub fn CronRuntime::export_snapshot(self : CronRuntime) -> String {
  let sb = StringBuilder()
  sb.write_string("CRONRUNTIME_V1\t\{self.clock.format()}\n")
  for j in self.jobs {
    let en = if j.enabled { "1" } else { "0" }
    let pol = encode_misfire_policy(j.misfire_policy)
    let delays = if j.retry_delays_seconds.length() == 0 {
      "-"
    } else {
      ints_to_csv(j.retry_delays_seconds)
    }
    sb.write_string(
      "JOB\t\{j.name}\t\{j.expr.to_canonical_string()}\t\{en}\t\{pol}\t\{j.max_jitter_seconds}\t\{delays}\t\{encode_opt_dt(j.last_fired)}\t\{encode_opt_dt(j.next_fire)}\t\{encode_opt_dt(j.pending_retry_at)}\t\{j.retry_attempt}\t\{j.total_runs}\t\{j.total_failures}\n",
    )
  }
  sb.to_string()
}

///|
/// Restores a `CronRuntime` from a checkpoint string produced by `export_snapshot()`.
pub fn CronRuntime::import_snapshot(
  snapshot : String,
) -> Result[CronRuntime, CronError] {
  let lines = split_by_char(trim_ascii(snapshot), '\n')
  if lines.length() == 0 {
    return Err(InvalidFieldValue("snapshot", "empty snapshot"))
  }
  let header = split_by_char(trim_ascii(lines[0]), '\t')
  if header.length() != 2 || header[0] != "CRONRUNTIME_V1" {
    return Err(InvalidFieldValue("snapshot", "invalid snapshot header"))
  }
  let clock = match DateTime::parse_iso8601(header[1]) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  let rt = CronRuntime::new(clock)
  for i = 1; i < lines.length(); i = i + 1 {
    let line = trim_ascii(lines[i])
    if line.length() == 0 {
      continue
    }
    let cols = split_by_char(line, '\t')
    if cols.length() != 13 || cols[0] != "JOB" {
      return Err(
        InvalidFieldValue("snapshot", "malformed job row on line \{i + 1}"),
      )
    }
    let expr = match parse(cols[2]) {
      Ok(e) => e
      Err(e) => return Err(e)
    }
    let enabled = cols[3] == "1"
    let pol = match decode_misfire_policy(cols[4]) {
      Ok(p) => p
      Err(e) => return Err(e)
    }
    let jitter = match parse_nonneg_int(cols[5]) {
      Some(v) => v
      None => return Err(InvalidFieldValue("snapshot", cols[5]))
    }
    let delays : Array[Int32] = []
    if cols[6] != "-" && cols[6].length() > 0 {
      for item in split_by_char(cols[6], ',') {
        match parse_nonneg_int(item) {
          Some(v) => delays.push(v)
          None => return Err(InvalidFieldValue("snapshot", item))
        }
      }
    }
    let last_fired = match decode_opt_dt(cols[7]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    let next_fire = match decode_opt_dt(cols[8]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    let pending_retry_at = match decode_opt_dt(cols[9]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    let retry_attempt = match parse_nonneg_int(cols[10]) {
      Some(v) => v
      None => return Err(InvalidFieldValue("snapshot", cols[10]))
    }
    let total_runs = match parse_nonneg_int(cols[11]) {
      Some(v) => v
      None => return Err(InvalidFieldValue("snapshot", cols[11]))
    }
    let total_failures = match parse_nonneg_int(cols[12]) {
      Some(v) => v
      None => return Err(InvalidFieldValue("snapshot", cols[12]))
    }
    rt.jobs.push({
      name: cols[1],
      expr,
      enabled,
      misfire_policy: pol,
      max_jitter_seconds: jitter,
      retry_delays_seconds: delays,
      last_fired,
      next_fire,
      pending_retry_at,
      retry_attempt,
      total_runs,
      total_failures,
    })
  }
  Ok(rt)
}
