///|
/// Execution load statistics for a Cron expression over a time window.
#derive(Eq, Debug)
pub(all) struct LoadStats {
  total_runs : Int32
  min_gap_seconds : Int64
  max_gap_seconds : Int64
  avg_gap_seconds : Int64
  busiest_hour : Int32
  busiest_hour_runs : Int32
  hourly_distribution : Array[Int32]
}

///|
/// Analyzes execution frequency, min/max/average intervals, and 24-hour distribution
/// over `[start, end]` (capped at `limit` samples, default 5000).
pub fn CronExpr::analyze_window(
  self : CronExpr,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 5000,
) -> LoadStats {
  let runs = self.between(start, end, limit~)
  let hist = Array::make(24, 0)
  for dt in runs {
    hist[dt.hour] += 1
  }
  let mut busiest_hour = 0
  let mut busiest_runs = 0
  for h = 0; h < 24; h = h + 1 {
    if hist[h] > busiest_runs {
      busiest_runs = hist[h]
      busiest_hour = h
    }
  }
  let total = runs.length()
  if total < 2 {
    return {
      total_runs: total,
      min_gap_seconds: 0L,
      max_gap_seconds: 0L,
      avg_gap_seconds: 0L,
      busiest_hour,
      busiest_hour_runs: busiest_runs,
      hourly_distribution: hist,
    }
  }
  let mut min_gap = runs[1].diff_seconds(runs[0])
  let mut max_gap = min_gap
  let mut sum_gap = 0L
  for i = 1; i < total; i = i + 1 {
    let gap = runs[i].diff_seconds(runs[i - 1])
    if gap < min_gap {
      min_gap = gap
    }
    if gap > max_gap {
      max_gap = gap
    }
    sum_gap += gap
  }
  let avg_gap = sum_gap / (total - 1).to_int64()
  {
    total_runs: total,
    min_gap_seconds: min_gap,
    max_gap_seconds: max_gap,
    avg_gap_seconds: avg_gap,
    busiest_hour,
    busiest_hour_runs: busiest_runs,
    hourly_distribution: hist,
  }
}

///|
/// Estimates how many times this Cron expression executes in the given `(year, month)`.
pub fn CronExpr::estimate_monthly_runs(
  self : CronExpr,
  year : Int32,
  month : Int32,
  limit~ : Int32 = 50000,
) -> Int32 {
  let dim = days_in_month(year, month)
  if dim == 0 {
    return 0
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
  self.count_between(start, end, limit~)
}

///|
/// Estimates how many times this Cron expression executes across an entire `year`.
pub fn CronExpr::estimate_yearly_runs(
  self : CronExpr,
  year : Int32,
  limit~ : Int32 = 100000,
) -> Int32 {
  let start : DateTime = {
    year,
    month: 1,
    day: 1,
    hour: 0,
    minute: 0,
    second: 0,
  }
  let end : DateTime = {
    year,
    month: 12,
    day: 31,
    hour: 23,
    minute: 59,
    second: 59,
  }
  self.count_between(start, end, limit~)
}

///|
/// Renders an ASCII 24-hour distribution chart from `LoadStats` (useful in CLI/Ops tools).
pub fn LoadStats::render_hourly_chart(self : LoadStats) -> String {
  let sb = StringBuilder()
  let max_v = if self.busiest_hour_runs > 0 {
    self.busiest_hour_runs
  } else {
    1
  }
  for h = 0; h < 24; h = h + 1 {
    let count = self.hourly_distribution[h]
    if count > 0 {
      let bars = count * 20 / max_v
      let bar_len = if bars < 1 { 1 } else { bars }
      sb.write_string("\{pad2(h)}:00 |")
      for i = 0; i < bar_len; i = i + 1 {
        sb.write_char('#')
      }
      sb.write_string(" (\{count})\n")
    }
  }
  sb.to_string()
}
