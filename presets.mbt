///|
/// Convenience preset constructors for common operations and business schedules.

///|
/// Fires every `n` minutes (`*/n * * * *`).
pub fn every_n_minutes(n : Int32) -> Result[CronExpr, CronError] {
  parse("*/\{n} * * * *")
}

///|
/// Fires every `n` hours on the hour (`0 */n * * *`).
pub fn every_n_hours(n : Int32) -> Result[CronExpr, CronError] {
  parse("0 */\{n} * * *")
}

///|
/// Fires every day at `hour:minute`.
pub fn daily_at(hour : Int32, minute : Int32) -> Result[CronExpr, CronError] {
  parse("\{minute} \{hour} * * *")
}

///|
/// Fires Monday through Friday at `hour:minute`.
pub fn weekdays_at(hour : Int32, minute : Int32) -> Result[CronExpr, CronError] {
  parse("\{minute} \{hour} * * 1-5")
}

///|
/// Fires once per week on `dow` (0=Sun..6=Sat) at `hour:minute`.
pub fn weekly_on(
  dow : Int32,
  hour : Int32,
  minute : Int32,
) -> Result[CronExpr, CronError] {
  parse("\{minute} \{hour} * * \{dow}")
}

///|
/// Fires once per month on `day` (1..31) at `hour:minute`.
pub fn monthly_on(
  day : Int32,
  hour : Int32,
  minute : Int32,
) -> Result[CronExpr, CronError] {
  parse("\{minute} \{hour} \{day} * *")
}

///|
/// Fires on the last day of every month (`L`) at `hour:minute`.
pub fn month_end_at(
  hour : Int32,
  minute : Int32,
) -> Result[CronExpr, CronError] {
  parse("\{minute} \{hour} L * *")
}

///|
/// Fires on the 1st of Jan, Apr, Jul, Oct at `hour:minute`.
pub fn quarterly_start_at(
  hour : Int32,
  minute : Int32,
) -> Result[CronExpr, CronError] {
  parse("\{minute} \{hour} 1 1,4,7,10 *")
}

///|
/// Fires every `step_min` minutes during business hours (09:00–17:59, Mon–Fri).
pub fn business_hours_every(step_min : Int32) -> Result[CronExpr, CronError] {
  parse("*/\{step_min} 9-17 * * 1-5")
}
