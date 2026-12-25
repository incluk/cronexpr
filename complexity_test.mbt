///|
test "assess_risk classifies Low, Medium, High, and Critical Cron schedules" {
  let daily = match @cronexpr.parse("@daily") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(daily.assess_risk().tier, @cronexpr.Low)

  let hourly = match @cronexpr.parse("0 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(hourly.assess_risk().tier, @cronexpr.Medium)

  let every5m = match @cronexpr.parse("*/5 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(every5m.assess_risk().tier, @cronexpr.High)

  let submin = match @cronexpr.parse("*/10 * * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(submin.assess_risk().tier, @cronexpr.Critical)

  let impossible = match @cronexpr.parse("0 0 30 2 *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(impossible.assess_risk().tier, @cronexpr.Critical)
}
