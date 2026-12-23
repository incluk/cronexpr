///|
/// Computes a deterministic 64-bit FNV-1a hash from a string key and timestamp
/// for reproducible distributed jitter (no external RNG required).
fn fnv1a_jitter_offset(
  seed_key : String,
  ts : Int64,
  max_jitter : Int32,
) -> Int32 {
  if max_jitter <= 0 {
    return 0
  }
  let mut hash : UInt64 = 14695981039346656037UL
  let prime : UInt64 = 1099511628211UL
  for ch in seed_key {
    hash = hash ^ ch.to_int().to_uint64()
    hash = hash * prime
  }
  let u_ts = ts.reinterpret_as_uint64()
  for shift = 0; shift < 64; shift = shift + 8 {
    let byte = (u_ts >> shift) & 0xFFUL
    hash = hash ^ byte
    hash = hash * prime
  }
  let modulo = (max_jitter + 1).to_uint64()
  (hash % modulo).to_int()
}

///|
/// Computes the next trigger strictly after `after` and applies a deterministic
/// jitter delay in `[0, max_jitter_seconds]` derived from `(seed_key, trigger_timestamp)`.
/// Helps distributed fleets avoid thundering-herd spikes while remaining 100% reproducible.
pub fn CronExpr::next_with_jitter(
  self : CronExpr,
  after : DateTime,
  max_jitter_seconds : Int32,
  seed_key : String,
) -> DateTime? {
  match self.next(after) {
    None => None
    Some(base_dt) => {
      let offset = fnv1a_jitter_offset(
        seed_key,
        base_dt.to_unix_seconds(),
        max_jitter_seconds,
      )
      match base_dt.add_seconds(offset.to_int64()) {
        Ok(jittered) => Some(jittered)
        Err(_) => Some(base_dt)
      }
    }
  }
}

///|
/// Computes up to `count` upcoming triggers with deterministic per-occurrence jitter.
pub fn CronExpr::next_n_with_jitter(
  self : CronExpr,
  after : DateTime,
  count : Int32,
  max_jitter_seconds : Int32,
  seed_key : String,
) -> Array[DateTime] {
  let result : Array[DateTime] = []
  if count <= 0 {
    return result
  }
  let base_runs = self.next_n(after, count)
  for base_dt in base_runs {
    let offset = fnv1a_jitter_offset(
      seed_key,
      base_dt.to_unix_seconds(),
      max_jitter_seconds,
    )
    match base_dt.add_seconds(offset.to_int64()) {
      Ok(jittered) => result.push(jittered)
      Err(_) => result.push(base_dt)
    }
  }
  result
}

///|
/// Applies deterministic per-job jitter to all enabled jobs in a `Scheduler`
/// over `[start, end]` to produce a de-conflicted execution timeline.
pub fn Scheduler::jittered_timeline(
  self : Scheduler,
  start : DateTime,
  end : DateTime,
  max_jitter_seconds : Int32,
  limit~ : Int32 = 500,
) -> Array[ScheduledEvent] {
  let events : Array[ScheduledEvent] = []
  if limit <= 0 || start > end {
    return events
  }
  for j in self.jobs {
    if !j.enabled {
      continue
    }
    let runs = j.expr.between(start, end, limit~)
    for dt in runs {
      let offset = fnv1a_jitter_offset(
        j.name,
        dt.to_unix_seconds(),
        max_jitter_seconds,
      )
      let shifted = match dt.add_seconds(offset.to_int64()) {
        Ok(d) => d
        Err(_) => dt
      }
      events.push({ at: shifted, job_name: j.name, })
    }
  }
  events.sort_by(fn(a, b) {
    let cmp = Compare::compare(a.at, b.at)
    if cmp != 0 {
      cmp
    } else {
      a.job_name.compare(b.job_name)
    }
  })
  if events.length() > limit {
    let trimmed : Array[ScheduledEvent] = []
    for i = 0; i < limit; i = i + 1 {
      trimmed.push(events[i])
    }
    trimmed
  } else {
    events
  }
}
