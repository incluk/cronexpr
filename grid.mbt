///|
/// Renders an ASCII monthly calendar grid for `(year, month)` marking every day
/// on which this `CronExpr` triggers with `*` (e.g. `15*`), plus a monthly run summary.
pub fn CronExpr::render_month_calendar(
  self : CronExpr,
  year : Int32,
  month : Int32,
) -> String {
  let dim = days_in_month(year, month)
  if dim == 0 {
    return "Invalid month: \{year}-\{month}"
  }
  let start : DateTime = { year, month, day: 1, hour: 0, minute: 0, second: 0, }
  let end : DateTime = {
    year,
    month,
    day: dim,
    hour: 23,
    minute: 59,
    second: 59,
  }
  let runs = self.between(start, end, limit=50000)
  let active = Array::make(dim + 1, false)
  for dt in runs {
    active[dt.day] = true
  }
  let first_dow = start.day_of_week()
  let sb = StringBuilder()
  sb.write_string("     \{pad4(year)}-\{pad2(month)} (\{runs.length()} runs)\n")
  sb.write_string(" Su  Mo  Tu  We  Th  Fr  Sa\n")
  for i = 0; i < first_dow; i = i + 1 {
    sb.write_string("    ")
  }
  let mut col = first_dow
  for d = 1; d <= dim; d = d + 1 {
    let day_s = if d < 10 { " \{d}" } else { "\{d}" }
    let mark = if active[d] { "*" } else { " " }
    sb.write_string(" \{day_s}\{mark}")
    col += 1
    if col == 7 && d < dim {
      sb.write_char('\n')
      col = 0
    }
  }
  sb.write_char('\n')
  sb.to_string()
}
