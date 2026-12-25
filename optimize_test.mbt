///|
test "CronExpr::optimize simplifies 6-field zero-sec, verbose lists, and macros" {
  let e1 = match
    @cronexpr.parse("0 0,15,30,45 9,10,11 * * MON,TUE,WED,THU,FRI") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let r1 = e1.optimize()
  assert_true(r1.changed)
  assert_eq(r1.optimized, "*/15 9-11 * * 1-5")

  let e2 = match @cronexpr.parse("0 0 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let r2 = e2.optimize(prefer_macros=true)
  assert_eq(r2.optimized, "@daily")
  assert_true(r2.changed)
}
