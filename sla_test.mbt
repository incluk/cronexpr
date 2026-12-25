///|
test "simulate_sla computes delivery rate in basis points and missed triggers" {
  let expr = match @cronexpr.parse("0 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let out_s = match @cronexpr.DateTime::new(2026, 12, 24, 2, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let out_e = match @cronexpr.DateTime::new(2026, 12, 24, 4, 30) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let outage = match @cronexpr.TimeWindow::new("Region Outage", out_s, out_e) {
    Ok(w) => w
    Err(e) => fail("\{e}")
  }
  // 24 expected runs, 3 missed (02:00, 03:00, 04:00) => 21/24 = 87.50% (8750 bps)
  let rep = expr.simulate_sla(start, end, [outage], target_bps=9500)
  assert_eq(rep.expected_runs, 24)
  assert_eq(rep.successful_runs, 21)
  assert_eq(rep.missed_runs, 3)
  assert_eq(rep.delivery_rate_bps, 8750)
  assert_eq(rep.delivery_rate_percent(), "87.50%")
  assert_false(rep.meets_target)
}
