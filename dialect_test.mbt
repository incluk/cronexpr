///|
test "CronDialect converts weekday schedule across GitHub, Spring, Quartz, and AWS" {
  let expr = match @cronexpr.parse("30 9 * * MON-FRI") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(expr.to_dialect(@cronexpr.GitHubActions), Ok("30 9 * * 1-5"))
  assert_eq(expr.to_dialect(@cronexpr.Spring6), Ok("0 30 9 * * 1-5"))
  assert_eq(expr.to_dialect(@cronexpr.Quartz6), Ok("0 30 9 ? * 1-5"))
  assert_eq(expr.to_dialect(@cronexpr.Quartz7), Ok("0 30 9 ? * 1-5 *"))
  // AWS EventBridge shifts MON-FRI (1-5) -> 2-6 and wraps in cron(...)
  assert_eq(
    expr.to_dialect(@cronexpr.AwsEventBridge),
    Ok("cron(30 9 ? * 2-6 *)"),
  )
}

///|
test "CronDialect rejects incompatible features" {
  let quartz_l = match @cronexpr.parse("0 23 L * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(quartz_l.check_dialect(@cronexpr.GitHubActions).length() > 0)
  assert_true(quartz_l.to_dialect(@cronexpr.GitHubActions) is Err(_))
  assert_eq(
    quartz_l.to_dialect(@cronexpr.AwsEventBridge),
    Ok("cron(0 23 L * ? *)"),
  )
  let union_expr = match @cronexpr.parse("0 9 15 * 1") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(union_expr.to_dialect(@cronexpr.Quartz6) is Err(_))
}
