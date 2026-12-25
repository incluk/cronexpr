///|
test "CronExpr explain produces structured fields and ASCII breakdown table" {
  let expr = match @cronexpr.parse("0 10 ? * MON#2") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let exp = expr.explain()
  assert_eq(exp.fields.length(), 5)
  assert_eq(exp.fields[4].field_name, "day_of_week")
  assert_eq(exp.fields[4].special_count, 1)
  let table = exp.render_table()
  assert_true(table.contains("day_of_week"))
  assert_true(table.contains("1#2"))
  assert_true(table.contains("Health"))
}
