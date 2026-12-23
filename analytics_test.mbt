///|
test "analyze_window computes LoadStats and hourly histogram" {
  let expr = match @cronexpr.parse("*/15 9-11 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59, second=59) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let stats = expr.analyze_window(start, end)
  assert_eq(stats.total_runs, 12)
  assert_eq(stats.min_gap_seconds, 900L)
  assert_eq(stats.max_gap_seconds, 900L)
  assert_eq(stats.avg_gap_seconds, 900L)
  assert_eq(stats.busiest_hour_runs, 4)
  assert_true(stats.render_hourly_chart().contains("09:00 |"))
}

///|
test "estimate_monthly_runs and estimate_yearly_runs" {
  let daily = match @cronexpr.parse("@daily") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  // 2028 is leap year -> Feb has 29 days, year has 366 days
  assert_eq(daily.estimate_monthly_runs(2028, 2), 29)
  assert_eq(daily.estimate_monthly_runs(2027, 2), 28)
  assert_eq(daily.estimate_yearly_runs(2028), 366)
  assert_eq(daily.estimate_yearly_runs(2027), 365)
}
