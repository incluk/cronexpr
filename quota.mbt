///|
/// Rate-limit / budget guardrails for validating user-submitted Cron schedules
/// (prevents billing spikes or API rate-limit exhaustion).
#derive(Eq, Debug)
pub(all) struct QuotaPolicy {
  max_per_hour : Int32?
  max_per_day : Int32?
  min_interval_seconds : Int64?
}

///|
/// Creates a `QuotaPolicy`.
pub fn QuotaPolicy::new(
  max_per_hour~ : Int32? = None,
  max_per_day~ : Int32? = None,
  min_interval_seconds~ : Int64? = None,
) -> QuotaPolicy {
  { max_per_hour, max_per_day, min_interval_seconds, }
}

///|
/// Result of evaluating a `CronExpr` against a `QuotaPolicy`.
#derive(Eq, Debug)
pub(all) struct QuotaCheckResult {
  allowed : Bool
  violations : Array[String]
  peak_hourly_runs : Int32
  peak_daily_runs : Int32
  observed_min_gap_seconds : Int64?
}

///|
/// Validates this `CronExpr` over `[start, end]` against `policy`.
pub fn CronExpr::check_quota(
  self : CronExpr,
  start : DateTime,
  end : DateTime,
  policy : QuotaPolicy,
  limit~ : Int32 = 10000,
) -> QuotaCheckResult {
  let runs = self.between(start, end, limit~)
  let violations : Array[String] = []
  let mut peak_hour = 0
  let mut peak_day = 0
  let mut min_gap : Int64? = None
  if runs.length() > 0 {
    // Track runs per (year, month, day, hour) and per (year, month, day)
    let mut cur_day_key = (runs[0].year, runs[0].month, runs[0].day)
    let mut cur_day_count = 0
    let mut cur_hour_key = (
      runs[0].year,
      runs[0].month,
      runs[0].day,
      runs[0].hour,
    )
    let mut cur_hour_count = 0
    for i = 0; i < runs.length(); i = i + 1 {
      let dt = runs[i]
      let dk = (dt.year, dt.month, dt.day)
      if dk == cur_day_key {
        cur_day_count += 1
      } else {
        if cur_day_count > peak_day {
          peak_day = cur_day_count
        }
        cur_day_key = dk
        cur_day_count = 1
      }
      let hk = (dt.year, dt.month, dt.day, dt.hour)
      if hk == cur_hour_key {
        cur_hour_count += 1
      } else {
        if cur_hour_count > peak_hour {
          peak_hour = cur_hour_count
        }
        cur_hour_key = hk
        cur_hour_count = 1
      }
      if i > 0 {
        let gap = dt.diff_seconds(runs[i - 1])
        match min_gap {
          None => min_gap = Some(gap)
          Some(mg) => if gap < mg { min_gap = Some(gap) }
        }
      }
    }
    if cur_day_count > peak_day {
      peak_day = cur_day_count
    }
    if cur_hour_count > peak_hour {
      peak_hour = cur_hour_count
    }
  }
  match policy.max_per_hour {
    Some(limit_h) =>
      if peak_hour > limit_h {
        violations.push(
          "peak hourly runs (\{peak_hour}) exceeds max_per_hour (\{limit_h})",
        )
      }
    None => ()
  }
  match policy.max_per_day {
    Some(limit_d) =>
      if peak_day > limit_d {
        violations.push(
          "peak daily runs (\{peak_day}) exceeds max_per_day (\{limit_d})",
        )
      }
    None => ()
  }
  match (policy.min_interval_seconds, min_gap) {
    (Some(min_req), Some(obs)) =>
      if obs < min_req {
        violations.push(
          "minimum interval (\{obs}s) is below min_interval_seconds (\{min_req}s)",
        )
      }
    _ => ()
  }
  {
    allowed: violations.length() == 0,
    violations,
    peak_hourly_runs: peak_hour,
    peak_daily_runs: peak_day,
    observed_min_gap_seconds: min_gap,
  }
}
