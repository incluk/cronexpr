///|
/// Report produced by `CronExpr::check_execution_overlap` simulating job runtime
/// against scheduled trigger intervals to detect self-overlapping executions.
#derive(Eq, Debug)
pub(all) struct OverlapReport {
  total_runs : Int32
  job_duration_seconds : Int64
  will_overlap : Bool
  overlap_count : Int32
  max_concurrency : Int32
  first_overlap_at : DateTime?
  safe_max_duration_seconds : Int64
}

///|
/// Simulates executing this Cron job with a runtime of `job_duration_seconds`
/// across `[start, end]` to detect self-overlapping runs and peak concurrency.
pub fn CronExpr::check_execution_overlap(
  self : CronExpr,
  start : DateTime,
  end : DateTime,
  job_duration_seconds : Int64,
  limit~ : Int32 = 5000,
) -> OverlapReport {
  let runs = self.between(start, end, limit~)
  let total = runs.length()
  if total == 0 {
    return {
      total_runs: 0,
      job_duration_seconds,
      will_overlap: false,
      overlap_count: 0,
      max_concurrency: 0,
      first_overlap_at: None,
      safe_max_duration_seconds: 0L,
    }
  }
  if total == 1 {
    return {
      total_runs: 1,
      job_duration_seconds,
      will_overlap: false,
      overlap_count: 0,
      max_concurrency: 1,
      first_overlap_at: None,
      safe_max_duration_seconds: job_duration_seconds,
    }
  }
  let dur = if job_duration_seconds > 0L { job_duration_seconds } else { 0L }
  let ts : Array[Int64] = runs.map(fn(d) { d.to_unix_seconds() })
  let mut min_gap = ts[1] - ts[0]
  let mut overlap_count = 0
  let mut first_overlap : DateTime? = None
  let mut max_conc = 1
  for i = 0; i < total; i = i + 1 {
    if i > 0 {
      let gap = ts[i] - ts[i - 1]
      if gap < min_gap {
        min_gap = gap
      }
      if dur > gap {
        overlap_count += 1
        if first_overlap is None {
          first_overlap = Some(runs[i])
        }
      }
    }
    // Count how many runs are concurrently active at ts[i]
    let mut active = 1
    let mut k = i - 1
    while k >= 0 && ts[k] + dur > ts[i] {
      active += 1
      k -= 1
    }
    if active > max_conc {
      max_conc = active
    }
  }
  {
    total_runs: total,
    job_duration_seconds: dur,
    will_overlap: overlap_count > 0,
    overlap_count,
    max_concurrency: max_conc,
    first_overlap_at: first_overlap,
    safe_max_duration_seconds: min_gap,
  }
}
