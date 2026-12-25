///|
/// A Gregorian calendar date without time-of-day (`YYYY-MM-DD`).
#derive(Eq, Debug)
pub(all) struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// Validates and constructs a `Date`.
pub fn Date::new(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Result[Date, CronError] {
  if year < 1970 || year > 2999 {
    return Err(InvalidDateTime("year must be in 1970..2999, got \{year}"))
  }
  if month < 1 || month > 12 {
    return Err(InvalidDateTime("month must be in 1..12, got \{month}"))
  }
  let dim = days_in_month(year, month)
  if day < 1 || day > dim {
    return Err(InvalidDateTime("day must be in 1..\{dim}, got \{day}"))
  }
  Ok({ year, month, day, })
}

///|
/// Extracts the `Date` part from a `DateTime`.
pub fn Date::from_datetime(dt : DateTime) -> Date {
  { year: dt.year, month: dt.month, day: dt.day, }
}

///|
/// Returns day of week: 0 = Sunday .. 6 = Saturday.
pub fn Date::day_of_week(self : Date) -> Int32 {
  let dt : DateTime = {
    year: self.year,
    month: self.month,
    day: self.day,
    hour: 0,
    minute: 0,
    second: 0,
  }
  dt.day_of_week()
}

///|
/// Returns true if this date falls on Saturday or Sunday.
pub fn Date::is_weekend(self : Date) -> Bool {
  let d = self.day_of_week()
  d == 0 || d == 6
}

///|
/// Returns true if this date falls on Monday through Friday.
pub fn Date::is_weekday(self : Date) -> Bool {
  !self.is_weekend()
}

///|
/// Shifts this date by `delta_days` (positive or negative).
pub fn Date::add_days(
  self : Date,
  delta_days : Int32,
) -> Result[Date, CronError] {
  let days = days_from_civil(self.year, self.month, self.day) +
    delta_days.to_int64()
  if days < 0L {
    return Err(InvalidDateTime("date shifted before 1970-01-01"))
  }
  let (y, m, d) = civil_from_days(days)
  if y > 2999 {
    return Err(InvalidDateTime("date shifted beyond year 2999"))
  }
  Ok({ year: y, month: m, day: d, })
}

///|
/// Formats as `YYYY-MM-DD`.
pub fn Date::format(self : Date) -> String {
  "\{pad4(self.year)}-\{pad2(self.month)}-\{pad2(self.day)}"
}

///|
pub impl Show for Date with fn output(self, logger) {
  logger.write_string(self.format())
}

///|
pub impl Compare for Date with fn compare(self, other) {
  if self.year != other.year {
    return self.year.compare(other.year)
  }
  if self.month != other.month {
    return self.month.compare(other.month)
  }
  self.day.compare(other.day)
}

///|
/// Policy controlling how a Cron trigger behaves when it lands on a holiday or non-business day.
#derive(Eq, Debug)
pub(all) enum HolidayPolicy {
  /// Skip the occurrence completely and wait for the next regular trigger on a business day.
  Skip
  /// Roll the trigger forward to the next business day (preserving hour/minute/second).
  NextBusinessDay
  /// Roll the trigger backward to the previous business day (preserving hour/minute/second).
  PrevBusinessDay
}

///|
/// Floating annual holiday rules (such as US Thanksgiving = 4th Thursday of Nov,
/// Memorial Day = last Monday of May, Mother's Day = 2nd Sunday of May).
#derive(Eq, Debug)
pub(all) enum FloatingHolidayRule {
  /// `(month, dow, nth)`: `nth` (1..5) occurrence of weekday `dow` (0=Sun..6=Sat) in `month`.
  NthWeekdayInMonth(Int32, Int32, Int32)
  /// `(month, dow)`: last occurrence of weekday `dow` (0=Sun..6=Sat) in `month`.
  LastWeekdayInMonth(Int32, Int32)
}

///|
/// A configurable holiday and business-day calendar supporting:
/// - Fixed annual solar holidays (`fixed_dates`)
/// - Specific holiday dates (`specific_dates`, e.g. Lunar holidays)
/// - Floating Nth/Last weekday rules (`floating_rules`, e.g. US Federal holidays)
/// - Official weekend makeup workdays (`makeup_workdays`, e.g. 中国调休补班日).
pub struct HolidayCalendar {
  name : String
  skip_weekends : Bool
  fixed_dates : Array[(Int32, Int32)]
  specific_dates : Array[Date]
  floating_rules : Array[FloatingHolidayRule]
  makeup_workdays : Array[Date]
}

///|
/// Creates a custom `HolidayCalendar`.
pub fn HolidayCalendar::new(
  name : String,
  skip_weekends~ : Bool = true,
) -> HolidayCalendar {
  {
    name,
    skip_weekends,
    fixed_dates: [],
    specific_dates: [],
    floating_rules: [],
    makeup_workdays: [],
  }
}

///|
/// Preset calendar skipping Saturdays and Sundays only.
pub fn HolidayCalendar::weekends_only() -> HolidayCalendar {
  HolidayCalendar::new("Weekends Only", skip_weekends=true)
}

///|
/// Preset calendar with fixed Chinese statutory solar holidays
/// (New Year Jan 1, Labor Day May 1, National Day Oct 1-3) + weekends.
pub fn HolidayCalendar::cn_fixed() -> HolidayCalendar {
  {
    name: "CN Fixed Holidays",
    skip_weekends: true,
    fixed_dates: [(1, 1), (5, 1), (10, 1), (10, 2), (10, 3)],
    specific_dates: [],
    floating_rules: [],
    makeup_workdays: [],
  }
}

///|
/// Preset calendar with fixed US federal solar holidays
/// (New Year Jan 1, Juneteenth Jun 19, Independence Day Jul 4, Veterans Day Nov 11, Christmas Dec 25) + weekends.
pub fn HolidayCalendar::us_fixed() -> HolidayCalendar {
  {
    name: "US Fixed Holidays",
    skip_weekends: true,
    fixed_dates: [(1, 1), (6, 19), (7, 4), (11, 11), (12, 25)],
    specific_dates: [],
    floating_rules: [],
    makeup_workdays: [],
  }
}

///|
/// Complete US Federal Holiday calendar combining all fixed solar holidays and
/// floating Monday/Thursday holidays (MLK Day, Presidents' Day, Memorial Day,
/// Labor Day, Columbus Day, and Thanksgiving).
pub fn HolidayCalendar::us_federal() -> HolidayCalendar {
  {
    name: "US Federal Holidays",
    skip_weekends: true,
    fixed_dates: [(1, 1), (6, 19), (7, 4), (11, 11), (12, 25)],
    specific_dates: [],
    floating_rules: [
      NthWeekdayInMonth(1, 1, 3), // MLK Jr. Day: 3rd Mon in Jan
      NthWeekdayInMonth(2, 1, 3), // Presidents' Day: 3rd Mon in Feb
      LastWeekdayInMonth(5, 1), // Memorial Day: Last Mon in May
      NthWeekdayInMonth(9, 1, 1), // Labor Day: 1st Mon in Sep
      NthWeekdayInMonth(10, 1, 2), // Columbus Day: 2nd Mon in Oct
      NthWeekdayInMonth(11, 4, 4), // Thanksgiving: 4th Thu in Nov
    ],
    makeup_workdays: [],
  }
}

///|
/// Adds a recurring annual holiday `(month, day)`.
pub fn HolidayCalendar::add_fixed_holiday(
  self : HolidayCalendar,
  month : Int32,
  day : Int32,
) -> HolidayCalendar {
  self.fixed_dates.push((month, day))
  self
}

///|
/// Adds a one-off specific holiday `Date` (e.g. lunar holidays or company closure days).
pub fn HolidayCalendar::add_date(
  self : HolidayCalendar,
  date : Date,
) -> HolidayCalendar {
  self.specific_dates.push(date)
  self
}

///|
/// Marks a weekend date as an official makeup workday (`调休补班`), overriding `skip_weekends`.
pub fn HolidayCalendar::add_makeup_workday(
  self : HolidayCalendar,
  date : Date,
) -> HolidayCalendar {
  self.makeup_workdays.push(date)
  self
}

///|
/// Adds a floating holiday rule (e.g. `NthWeekdayInMonth(11, 4, 4)` for Thanksgiving).
pub fn HolidayCalendar::add_floating_rule(
  self : HolidayCalendar,
  rule : FloatingHolidayRule,
) -> HolidayCalendar {
  self.floating_rules.push(rule)
  self
}

///|
/// Returns the calendar name.
pub fn HolidayCalendar::name(self : HolidayCalendar) -> String {
  self.name
}

///|
/// Returns true if `date` is a holiday or (when `skip_weekends` is true and not a
/// `makeup_workdays` override) a weekend.
pub fn HolidayCalendar::is_holiday(self : HolidayCalendar, date : Date) -> Bool {
  // Explicit makeup workdays (中国调休补班) override weekend skipping!
  for mw in self.makeup_workdays {
    if mw == date {
      return false
    }
  }
  if self.skip_weekends && date.is_weekend() {
    return true
  }
  for item in self.fixed_dates {
    let (m, d) = item
    if date.month == m && date.day == d {
      return true
    }
  }
  for sd in self.specific_dates {
    if sd == date {
      return true
    }
  }
  if self.floating_rules.length() > 0 {
    let dow = date.day_of_week()
    let dim = days_in_month(date.year, date.month)
    for rule in self.floating_rules {
      match rule {
        NthWeekdayInMonth(m, target_dow, nth) =>
          if date.month == m &&
            dow == target_dow &&
            (date.day - 1) / 7 + 1 == nth {
            return true
          }
        LastWeekdayInMonth(m, target_dow) =>
          if date.month == m && dow == target_dow && date.day + 7 > dim {
            return true
          }
      }
    }
  }
  false
}

///|
/// Returns true if `date` is a business day under this calendar.
pub fn HolidayCalendar::is_business_day(
  self : HolidayCalendar,
  date : Date,
) -> Bool {
  !self.is_holiday(date)
}

///|
/// Returns the earliest business day on or after `date`.
pub fn HolidayCalendar::next_business_day(
  self : HolidayCalendar,
  date : Date,
) -> Date? {
  let mut cur = date
  for i = 0; i < 366; i = i + 1 {
    if self.is_business_day(cur) {
      return Some(cur)
    }
    match cur.add_days(1) {
      Ok(next_d) => cur = next_d
      Err(_) => return None
    }
  }
  None
}

///|
/// Returns the latest business day on or before `date`.
pub fn HolidayCalendar::prev_business_day(
  self : HolidayCalendar,
  date : Date,
) -> Date? {
  let mut cur = date
  for i = 0; i < 366; i = i + 1 {
    if self.is_business_day(cur) {
      return Some(cur)
    }
    match cur.add_days(-1) {
      Ok(prev_d) => cur = prev_d
      Err(_) => return None
    }
  }
  None
}

///|
/// Computes the next business-day-adjusted trigger strictly after `after`
/// according to `calendar` and `policy`.
pub fn CronExpr::next_with_calendar(
  self : CronExpr,
  after : DateTime,
  calendar : HolidayCalendar,
  policy : HolidayPolicy,
) -> DateTime? {
  let mut cursor = after
  for i = 0; i < 1000; i = i + 1 {
    let candidate = match self.next(cursor) {
      Some(dt) => dt
      None => return None
    }
    let d = Date::from_datetime(candidate)
    if calendar.is_business_day(d) {
      return Some(candidate)
    }
    match policy {
      Skip => cursor = candidate
      NextBusinessDay =>
        match calendar.next_business_day(d) {
          Some(bd) => {
            let shifted : DateTime = {
              year: bd.year,
              month: bd.month,
              day: bd.day,
              hour: candidate.hour,
              minute: candidate.minute,
              second: candidate.second,
            }
            if shifted > after {
              return Some(shifted)
            }
            cursor = candidate
          }
          None => return None
        }
      PrevBusinessDay =>
        match calendar.prev_business_day(d) {
          Some(bd) => {
            let shifted : DateTime = {
              year: bd.year,
              month: bd.month,
              day: bd.day,
              hour: candidate.hour,
              minute: candidate.minute,
              second: candidate.second,
            }
            if shifted > after {
              return Some(shifted)
            }
            cursor = candidate
          }
          None => return None
        }
    }
  }
  None
}

///|
/// Computes up to `count` upcoming business-day-adjusted triggers strictly after `after`.
pub fn CronExpr::next_n_with_calendar(
  self : CronExpr,
  after : DateTime,
  count : Int32,
  calendar : HolidayCalendar,
  policy : HolidayPolicy,
) -> Array[DateTime] {
  let result : Array[DateTime] = []
  if count <= 0 {
    return result
  }
  let mut cursor = after
  for i = 0; i < count; i = i + 1 {
    match self.next_with_calendar(cursor, calendar, policy) {
      Some(dt) => {
        result.push(dt)
        cursor = dt
      }
      None => break
    }
  }
  result
}
