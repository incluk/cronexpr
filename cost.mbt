///|
/// Exact integer FinOps cost model (in micro-units: 1,000,000 micros = 1.00 currency unit)
/// to avoid floating-point rounding errors when forecasting Serverless / CI / Batch budgets.
#derive(Eq, Debug)
pub(all) struct CostModel {
  currency : String
  cost_per_run_micros : Int64
  duration_seconds : Int64
  cost_per_second_micros : Int64
}

///|
/// Creates a `CostModel`.
pub fn CostModel::new(
  currency~ : String = "USD",
  cost_per_run_micros~ : Int64 = 0L,
  duration_seconds~ : Int64 = 0L,
  cost_per_second_micros~ : Int64 = 0L,
) -> CostModel {
  { currency, cost_per_run_micros, duration_seconds, cost_per_second_micros, }
}

///|
/// Forecasted execution count, compute duration, and total cost over a period.
#derive(Eq, Debug)
pub(all) struct CostEstimate {
  currency : String
  runs : Int32
  total_compute_seconds : Int64
  total_cost_micros : Int64
}

///|
/// Formats `total_cost_micros` as a fixed 4-decimal currency string (e.g. `"USD 12.3450"`).
pub fn CostEstimate::format_cost(self : CostEstimate) -> String {
  let sign = if self.total_cost_micros < 0L { "-" } else { "" }
  let abs_m = if self.total_cost_micros < 0L {
    -self.total_cost_micros
  } else {
    self.total_cost_micros
  }
  let whole = abs_m / 1000000L
  let frac4 = (abs_m % 1000000L / 100L).to_int()
  "\{self.currency} \{sign}\{whole}.\{pad4(frac4)}"
}

///|
fn compute_cost_estimate(runs : Int32, model : CostModel) -> CostEstimate {
  let r64 = runs.to_int64()
  let per_run = model.cost_per_run_micros +
    model.duration_seconds * model.cost_per_second_micros
  {
    currency: model.currency,
    runs,
    total_compute_seconds: r64 * model.duration_seconds,
    total_cost_micros: r64 * per_run,
  }
}

///|
/// Estimates execution cost of this `CronExpr` for `(year, month)`.
pub fn CronExpr::estimate_monthly_cost(
  self : CronExpr,
  year : Int32,
  month : Int32,
  model : CostModel,
) -> CostEstimate {
  let runs = self.estimate_monthly_runs(year, month)
  compute_cost_estimate(runs, model)
}

///|
/// Estimates execution cost of this `CronExpr` for an entire `year`.
pub fn CronExpr::estimate_yearly_cost(
  self : CronExpr,
  year : Int32,
  model : CostModel,
) -> CostEstimate {
  let runs = self.estimate_yearly_runs(year)
  compute_cost_estimate(runs, model)
}
