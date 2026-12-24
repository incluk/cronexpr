///|
test "render_month_calendar highlights active trigger days" {
  let expr = match @cronexpr.parse("0 10 ? * MON#2") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  // 2nd Monday of Jan 2027 is Jan 11
  let cal = expr.render_month_calendar(2027, 1)
  assert_true(cal.contains("2027-01 (1 runs)"))
  assert_true(cal.contains("11*"))
  assert_false(cal.contains("12*"))
}
