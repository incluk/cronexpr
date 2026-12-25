///|
/// Renders a 7-day × 24-hour ASCII execution heatmap starting on `start_date`.
/// Intensity glyphs: `.` (0 runs), `o` (1 run), `O` (2-4 runs), `#` (5+ runs).
pub fn CronExpr::render_weekly_heatmap(
  self : CronExpr,
  start_date : Date,
) -> String {
  let end_date = match start_date.add_days(6) {
    Ok(d) => d
    Err(_) => start_date
  }
  let start_dt : DateTime = {
    year: start_date.year,
    month: start_date.month,
    day: start_date.day,
    hour: 0,
    minute: 0,
    second: 0,
  }
  let end_dt : DateTime = {
    year: end_date.year,
    month: end_date.month,
    day: end_date.day,
    hour: 23,
    minute: 59,
    second: 59,
  }
  let runs = self.between(start_dt, end_dt, limit=100000)
  // 7 rows (day offset 0..6) x 24 columns (hour 0..23)
  let base_days = days_from_civil(
    start_date.year,
    start_date.month,
    start_date.day,
  )
  let grid = Array::make(7 * 24, 0)
  for dt in runs {
    let offset = (days_from_civil(dt.year, dt.month, dt.day) - base_days).to_int()
    if offset >= 0 && offset < 7 {
      grid[offset * 24 + dt.hour] += 1
    }
  }
  let sb = StringBuilder()
  sb.write_string(
    "Weekly Heatmap \{start_date} .. \{end_date} (\{runs.length()} runs) [. = 0, o = 1, O = 2-4, # = 5+]\n",
  )
  sb.write_string("Date       (Day) | 000000000011111111112222\n")
  sb.write_string("                 | 012345678901234567890123\n")
  sb.write_string("-----------------+-------------------------\n")
  for d = 0; d < 7; d = d + 1 {
    let cur_d = match start_date.add_days(d) {
      Ok(dt) => dt
      Err(_) => start_date
    }
    let dow_s = systemd_dow_name(cur_d.day_of_week())
    sb.write_string("\{cur_d} (\{dow_s}) | ")
    for h = 0; h < 24; h = h + 1 {
      let c = grid[d * 24 + h]
      let ch = if c == 0 {
        '.'
      } else if c == 1 {
        'o'
      } else if c <= 4 {
        'O'
      } else {
        '#'
      }
      sb.write_char(ch)
    }
    sb.write_char('\n')
  }
  sb.to_string()
}
