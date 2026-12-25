///|
/// SRE SLA delivery simulation report for a Cron job subject to outage windows.
#derive(Eq, Debug)
pub(all) struct SlaReport {
  expected_runs : Int32
  successful_runs : Int32
  missed_runs : Int32
  /// Delivery rate in basis points (0..10000, where 9950 means 99.50%).
  delivery_rate_bps : Int32
  target_bps : Int32
  meets_target : Bool
  missed_timestamps : Array[DateTime]
}

///|
/// Formats the delivery rate as a human-readable percentage string (e.g. `"99.50%"`).
pub fn SlaReport::delivery_rate_percent(self : SlaReport) -> String {
  let whole = self.delivery_rate_bps / 100
  let frac = self.delivery_rate_bps % 100
  "\{whole}.\{pad2(frac)}%"
}

///|
/// Simulates SLA delivery of this `CronExpr` over `[start, end]` given a list of
/// downtime `outages`, evaluating whether delivery meets `target_bps` (default 9900 = 99.00%).
pub fn CronExpr::simulate_sla(
  self : CronExpr,
  start : DateTime,
  end : DateTime,
  outages : Array[TimeWindow],
  target_bps~ : Int32 = 9900,
  limit~ : Int32 = 50000,
) -> SlaReport {
  let runs = self.between(start, end, limit~)
  let expected = runs.length()
  let missed : Array[DateTime] = []
  for dt in runs {
    if is_in_blackout(dt, outages) {
      missed.push(dt)
    }
  }
  let missed_count = missed.length()
  let success = expected - missed_count
  let rate_bps = if expected == 0 { 10000 } else { success * 10000 / expected }
  {
    expected_runs: expected,
    successful_runs: success,
    missed_runs: missed_count,
    delivery_rate_bps: rate_bps,
    target_bps,
    meets_target: rate_bps >= target_bps,
    missed_timestamps: missed,
  }
}
