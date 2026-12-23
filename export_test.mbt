///|
test "JSON export helpers produce valid structured JSON" {
  let expr = match @cronexpr.parse("0 9 * * 1-5") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let j = expr.to_json()
  assert_true(j.contains("\"canonical\":\"0 9 * * 1-5\""))
  assert_true(j.contains("\"health_score\":100"))
  assert_true(j.contains("\"diagnostics\":[]"))

  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let stats_json = expr.analyze_window(start, end).to_json()
  assert_true(stats_json.contains("\"total_runs\":1"))
  assert_true(stats_json.contains("\"busiest_hour\":9"))
}
