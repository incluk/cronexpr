///|
test "check_dst_safety flags 01:00-03:59 local schedules and passes safe hours" {
  let risky = match @cronexpr.parse("30 2 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let r1 = risky.check_dst_safety()
  assert_eq(r1.risk, @cronexpr.TransitionHourRisk)
  assert_eq(r1.affected_hours, [2])

  let safe = match @cronexpr.parse("0 9 * * 1-5") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let r2 = safe.check_dst_safety()
  assert_eq(r2.risk, @cronexpr.Safe)
  assert_eq(r2.affected_hours.length(), 0)
}
