///|
test "format_duration_en and format_duration_zh" {
  assert_eq(@cronexpr.format_duration_en(0L), "0s")
  assert_eq(@cronexpr.format_duration_en(93784L), "1d 2h 3m 4s")
  assert_eq(@cronexpr.format_duration_zh(0L), "0秒")
  assert_eq(@cronexpr.format_duration_zh(93784L), "1天 2小时 3分 4秒")
}

///|
test "CronExpr countdown_en and countdown_zh" {
  let expr = match @cronexpr.parse("0 12 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let now = match @cronexpr.DateTime::new(2026, 12, 24, 9, 30) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(expr.countdown_en(now), Some("in 2h 30m"))
  assert_eq(expr.countdown_zh(now), Some("2小时 30分后"))
}
