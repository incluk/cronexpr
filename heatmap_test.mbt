///|
test "render_weekly_heatmap displays 7x24 intensity glyphs" {
  let expr = match @cronexpr.parse("*/15 9-11 * * MON-FRI") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.Date::new(2026, 12, 21) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let map = expr.render_weekly_heatmap(start)
  assert_true(map.contains("Weekly Heatmap 2026-12-21 .. 2026-12-27"))
  // 4 runs per hour (09, 10, 11) -> "OOO" on weekdays
  assert_true(map.contains("OOO"))
  // Weekend rows have all dots
  assert_true(map.contains("(Sat) | ........................"))
}
