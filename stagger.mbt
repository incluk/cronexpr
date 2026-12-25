///|
/// A job with an automatically staggered Cron expression to prevent fleet-wide collisions.
#derive(Eq, Debug)
pub(all) struct StaggeredJob {
  name : String
  expr : CronExpr
  offset_minutes : Int32
}

///|
/// Evenly staggers hourly jobs across the 60-minute clock starting from `start_minute`
/// (e.g. 4 services -> `:00`, `:15`, `:30`, `:45`).
pub fn stagger_hourly(
  names : Array[String],
  start_minute~ : Int32 = 0,
) -> Array[StaggeredJob] {
  let out : Array[StaggeredJob] = []
  let n = names.length()
  if n == 0 {
    return out
  }
  let base = if start_minute >= 0 && start_minute <= 59 {
    start_minute
  } else {
    0
  }
  for i = 0; i < n; i = i + 1 {
    let offset = i * 60 / n
    let min = (base + offset) % 60
    match parse("\{min} * * * *") {
      Ok(expr) => out.push({ name: names[i], expr, offset_minutes: offset, })
      Err(_) => ()
    }
  }
  out
}

///|
/// Evenly staggers daily jobs across an off-peak hour window `[start_hour, end_hour]`
/// (inclusive, e.g. `00:00` to `05:59` for nightly batch pipelines).
pub fn stagger_daily(
  names : Array[String],
  start_hour~ : Int32 = 0,
  end_hour~ : Int32 = 5,
) -> Array[StaggeredJob] {
  let out : Array[StaggeredJob] = []
  let n = names.length()
  if n == 0 {
    return out
  }
  let sh = if start_hour >= 0 && start_hour <= 23 { start_hour } else { 0 }
  let eh = if end_hour >= sh && end_hour <= 23 { end_hour } else { sh }
  let total_mins = (eh - sh + 1) * 60
  for i = 0; i < n; i = i + 1 {
    let offset = i * total_mins / n
    let total = sh * 60 + offset
    let hr = total / 60 % 24
    let min = total % 60
    match parse("\{min} \{hr} * * *") {
      Ok(expr) => out.push({ name: names[i], expr, offset_minutes: offset, })
      Err(_) => ()
    }
  }
  out
}

///|
/// Evenly staggers periodic `step_minutes`-interval jobs (e.g. `step_minutes=15` for 3 jobs
/// produces `0,15,30,45`, `5,20,35,50`, `10,25,40,55`).
pub fn stagger_interval(
  names : Array[String],
  step_minutes : Int32,
) -> Array[StaggeredJob] {
  let out : Array[StaggeredJob] = []
  let n = names.length()
  if n == 0 || step_minutes <= 0 || step_minutes > 60 {
    return out
  }
  for i = 0; i < n; i = i + 1 {
    let offset = i * step_minutes / n
    let mins : Array[Int32] = []
    let mut m = offset
    while m < 60 {
      mins.push(m)
      m += step_minutes
    }
    let min_str = ints_to_csv(mins)
    match parse("\{min_str} * * * *") {
      Ok(expr) => out.push({ name: names[i], expr, offset_minutes: offset, })
      Err(_) => ()
    }
  }
  out
}
