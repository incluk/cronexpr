///|
test "FinOps CostEstimate forecasts exact monthly and yearly budgets" {
  // 1000 micros ($0.001) per run + 10s * 500 micros/s ($0.005) = $0.006 per run
  let model = @cronexpr.CostModel::new(
    currency="USD",
    cost_per_run_micros=1000L,
    duration_seconds=10L,
    cost_per_second_micros=500L,
  )
  let daily = match @cronexpr.parse("@daily") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  // Jan 2027 has 31 days => 31 * 6000 = 186,000 micros = USD 0.1860
  let jan = daily.estimate_monthly_cost(2027, 1, model)
  assert_eq(jan.runs, 31)
  assert_eq(jan.total_compute_seconds, 310L)
  assert_eq(jan.total_cost_micros, 186000L)
  assert_eq(jan.format_cost(), "USD 0.1860")

  // 2027 has 365 days => 365 * 6000 = 2,190,000 micros = USD 2.1900
  let yr = daily.estimate_yearly_cost(2027, model)
  assert_eq(yr.runs, 365)
  assert_eq(yr.format_cost(), "USD 2.1900")
}
