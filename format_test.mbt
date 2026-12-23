///|
test "extended macros expansion and equivalence" {
  let daily = match @cronexpr.parse("@daily") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let explicit = match @cronexpr.parse("0 0 0 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(daily.equivalent(explicit))
  assert_eq(daily.to_canonical_string(), "0 0 * * *")
  assert_eq(daily.to_six_field_string(), "0 0 0 * * *")
  assert_eq(explicit.to_five_field_string(), Some("0 0 * * *"))

  let q = match @cronexpr.parse("@quarterly") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(q.to_canonical_string(), "0 0 1 */3 *")

  let bh = match @cronexpr.parse("@business_hours") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(bh.to_canonical_string(), "0 9-17 * * 1-5")

  let eom = match @cronexpr.parse("@end_of_month") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(eom.to_canonical_string(), "0 0 L * *")
}

///|
test "7-field Quartz year scheduling and descriptions" {
  let expr = match @cronexpr.parse("0 0 12 1 1 ? 2028-2030") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(expr.has_year())
  assert_eq(expr.to_canonical_string(), "0 0 12 1 1 * 2028-2030")
  assert_eq(expr.to_five_field_string(), None)
  let start = match @cronexpr.DateTime::new(2026, 12, 23, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let runs = expr.next_n(start, 5)
  assert_eq(runs.length(), 3)
  assert_eq(runs[0].format(), "2028-01-01 12:00:00")
  assert_eq(runs[1].format(), "2029-01-01 12:00:00")
  assert_eq(runs[2].format(), "2030-01-01 12:00:00")
  assert_true(expr.describe_zh().contains("2028-2030 年"))
  assert_true(expr.describe_en().contains("in year 2028-2030"))
}

///|
test "canonical formatting compresses ranges and steps" {
  let expr = match
    @cronexpr.parse("0,15,30,45 9,10,11,12 * * MON,TUE,WED,THU,FRI") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(expr.to_canonical_string(), "*/15 9-12 * * 1-5")
}
