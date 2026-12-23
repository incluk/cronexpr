///|
test "TimeWindow blackout skips maintenance freeze intervals" {
  let freeze_start = match @cronexpr.DateTime::new(2026, 12, 24, 2, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let freeze_end = match @cronexpr.DateTime::new(2026, 12, 24, 4, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let win = match
    @cronexpr.TimeWindow::new("DB Maintenance", freeze_start, freeze_end) {
    Ok(w) => w
    Err(e) => fail("\{e}")
  }
  let expr = match @cronexpr.parse("0 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 30) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // 01:00 OK, 02:00-04:00 skipped, 05:00 OK, 06:00 OK
  let runs = expr.next_n_outside_blackouts(start, 3, [win])
  assert_eq(runs.length(), 3)
  assert_eq(runs[0].format(), "2026-12-24 01:00:00")
  assert_eq(runs[1].format(), "2026-12-24 05:00:00")
  assert_eq(runs[2].format(), "2026-12-24 06:00:00")
}
