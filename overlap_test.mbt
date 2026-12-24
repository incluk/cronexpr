///|
test "check_execution_overlap detects self-overlapping jobs and peak concurrency" {
  let expr = match @cronexpr.parse("*/5 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 9, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 9, 30) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // 4-minute runtime (240s) fits inside 5-minute interval (300s) -> safe
  let safe = expr.check_execution_overlap(start, end, 240L)
  assert_false(safe.will_overlap)
  assert_eq(safe.max_concurrency, 1)
  assert_eq(safe.safe_max_duration_seconds, 300L)

  // 12-minute runtime (720s) on a 5-minute schedule -> up to 3 concurrent runs!
  let risky = expr.check_execution_overlap(start, end, 720L)
  assert_true(risky.will_overlap)
  assert_eq(risky.max_concurrency, 3)
  assert_eq(
    risky.first_overlap_at.map(fn(d) { d.format() }),
    Some("2026-12-24 09:05:00"),
  )
}
