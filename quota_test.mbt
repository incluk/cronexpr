///|
test "QuotaPolicy enforces hourly, daily, and minimum-interval guardrails" {
  let policy = @cronexpr.QuotaPolicy::new(
    max_per_hour=Some(4),
    max_per_day=Some(48),
    min_interval_seconds=Some(600L),
  )
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59, second=59) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // Every 30 minutes -> 2/hour, 48/day, 1800s gap -> ALLOWED
  let ok_expr = match @cronexpr.parse("*/30 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let res_ok = ok_expr.check_quota(start, end, policy)
  assert_true(res_ok.allowed)
  assert_eq(res_ok.peak_hourly_runs, 2)
  assert_eq(res_ok.peak_daily_runs, 48)

  // Every 5 minutes -> 12/hour, 288/day, 300s gap -> REJECTED (3 violations)
  let bad_expr = match @cronexpr.parse("*/5 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let res_bad = bad_expr.check_quota(start, end, policy)
  assert_false(res_bad.allowed)
  assert_eq(res_bad.violations.length(), 3)
}
