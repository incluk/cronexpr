///|
/// Fluent, type-safe builder for constructing Cron expressions programmatically.
pub struct CronBuilder {
  mut use_seconds : Bool
  mut second : String
  mut minute : String
  mut hour : String
  mut day_of_month : String
  mut month : String
  mut day_of_week : String
}

///|
/// Creates a new `CronBuilder` initialized to `* * * * *` (every minute).
pub fn CronBuilder::new() -> CronBuilder {
  {
    use_seconds: false,
    second: "0",
    minute: "*",
    hour: "*",
    day_of_month: "*",
    month: "*",
    day_of_week: "*",
  }
}

///|
fn ints_to_csv(values : Array[Int32]) -> String {
  let parts = values.map(fn(v) { "\{v}" })
  join_strings(parts, ",")
}

///|
/// Sets a specific second (0..59) and enables 6-field mode.
pub fn CronBuilder::at_second(self : CronBuilder, sec : Int32) -> CronBuilder {
  self.use_seconds = true
  self.second = "\{sec}"
  self
}

///|
/// Fires every `n` seconds (`*/n`) and enables 6-field mode.
pub fn CronBuilder::every_n_seconds(
  self : CronBuilder,
  n : Int32,
) -> CronBuilder {
  self.use_seconds = true
  self.second = "*/\{n}"
  self
}

///|
/// Sets a specific minute (0..59).
pub fn CronBuilder::at_minute(self : CronBuilder, min : Int32) -> CronBuilder {
  self.minute = "\{min}"
  self
}

///|
/// Fires every `n` minutes (`*/n`).
pub fn CronBuilder::every_n_minutes(
  self : CronBuilder,
  n : Int32,
) -> CronBuilder {
  self.minute = "*/\{n}"
  self
}

///|
/// Sets a specific hour (0..23).
pub fn CronBuilder::at_hour(self : CronBuilder, hr : Int32) -> CronBuilder {
  self.hour = "\{hr}"
  self
}

///|
/// Fires every `n` hours (`*/n`).
pub fn CronBuilder::every_n_hours(self : CronBuilder, n : Int32) -> CronBuilder {
  self.hour = "*/\{n}"
  self
}

///|
/// Convenience method setting both hour and minute (`at_time(9, 30)` -> `30 9 ...`).
pub fn CronBuilder::at_time(
  self : CronBuilder,
  hr : Int32,
  min : Int32,
) -> CronBuilder {
  self.hour = "\{hr}"
  self.minute = "\{min}"
  self
}

///|
/// Restricts to specific days of month (1..31).
pub fn CronBuilder::on_days_of_month(
  self : CronBuilder,
  days : Array[Int32],
) -> CronBuilder {
  self.day_of_month = ints_to_csv(days)
  self
}

///|
/// Restricts to the last day of each month (`L`).
pub fn CronBuilder::on_last_day_of_month(self : CronBuilder) -> CronBuilder {
  self.day_of_month = "L"
  self
}

///|
/// Restricts to the last weekday (Mon-Fri) of each month (`LW`).
pub fn CronBuilder::on_last_weekday_of_month(self : CronBuilder) -> CronBuilder {
  self.day_of_month = "LW"
  self
}

///|
/// Restricts to the nearest weekday (Mon-Fri) to `day` (`nW`).
pub fn CronBuilder::on_nearest_weekday(
  self : CronBuilder,
  day : Int32,
) -> CronBuilder {
  self.day_of_month = "\{day}W"
  self
}

///|
/// Restricts to specific months (1..12).
pub fn CronBuilder::on_months(
  self : CronBuilder,
  months : Array[Int32],
) -> CronBuilder {
  self.month = ints_to_csv(months)
  self
}

///|
/// Restricts to weekdays Monday through Friday (`1-5`).
pub fn CronBuilder::weekdays(self : CronBuilder) -> CronBuilder {
  self.day_of_week = "1-5"
  self
}

///|
/// Restricts to weekends Saturday and Sunday (`0,6`).
pub fn CronBuilder::weekends(self : CronBuilder) -> CronBuilder {
  self.day_of_week = "0,6"
  self
}

///|
/// Restricts to specific days of week (0=Sun..6=Sat).
pub fn CronBuilder::on_days_of_week(
  self : CronBuilder,
  days : Array[Int32],
) -> CronBuilder {
  self.day_of_week = ints_to_csv(days)
  self
}

///|
/// Restricts to the `nth` (1..5) occurrence of weekday `dow` (0=Sun..6=Sat), e.g. `1#2`.
pub fn CronBuilder::on_nth_weekday(
  self : CronBuilder,
  dow : Int32,
  nth : Int32,
) -> CronBuilder {
  self.day_of_week = "\{dow}#\{nth}"
  self
}

///|
/// Restricts to the last occurrence of weekday `dow` (0=Sun..6=Sat) in each month, e.g. `5L`.
pub fn CronBuilder::on_last_weekday(
  self : CronBuilder,
  dow : Int32,
) -> CronBuilder {
  self.day_of_week = "\{dow}L"
  self
}

///|
/// Renders the canonical Cron expression string.
pub fn CronBuilder::to_cron_string(self : CronBuilder) -> String {
  if self.use_seconds {
    "\{self.second} \{self.minute} \{self.hour} \{self.day_of_month} \{self.month} \{self.day_of_week}"
  } else {
    "\{self.minute} \{self.hour} \{self.day_of_month} \{self.month} \{self.day_of_week}"
  }
}

///|
/// Validates and builds the `CronExpr`.
pub fn CronBuilder::build(self : CronBuilder) -> Result[CronExpr, CronError] {
  parse(self.to_cron_string())
}
