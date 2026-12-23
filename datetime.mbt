///|
/// A Gregorian calendar date and time with second precision.
#derive(Eq, Debug)
pub(all) struct DateTime {
  year : Int32
  month : Int32
  day : Int32
  hour : Int32
  minute : Int32
  second : Int32
}

///|
/// Returns true if the given Gregorian year is a leap year.
pub fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// Returns the number of days in the given month (1..12) of a year.
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// Validates and constructs a `DateTime`.
pub fn DateTime::new(
  year : Int32,
  month : Int32,
  day : Int32,
  hour : Int32,
  minute : Int32,
  second~ : Int32 = 0,
) -> Result[DateTime, CronError] {
  if year < 1970 || year > 2999 {
    return Err(InvalidDateTime("year must be in 1970..2999, got \{year}"))
  }
  if month < 1 || month > 12 {
    return Err(InvalidDateTime("month must be in 1..12, got \{month}"))
  }
  let max_day = days_in_month(year, month)
  if day < 1 || day > max_day {
    return Err(
      InvalidDateTime(
        "day must be in 1..\{max_day} for \{year}-\{month}, got \{day}",
      ),
    )
  }
  if hour < 0 || hour > 23 {
    return Err(InvalidDateTime("hour must be in 0..23, got \{hour}"))
  }
  if minute < 0 || minute > 59 {
    return Err(InvalidDateTime("minute must be in 0..59, got \{minute}"))
  }
  if second < 0 || second > 59 {
    return Err(InvalidDateTime("second must be in 0..59, got \{second}"))
  }
  Ok({ year, month, day, hour, minute, second, })
}

///|
/// Computes day of week using Sakamoto's algorithm: 0 = Sunday, 1 = Monday, ..., 6 = Saturday.
pub fn DateTime::day_of_week(self : DateTime) -> Int32 {
  let offsets = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
  let y = if self.month < 3 { self.year - 1 } else { self.year }
  (y + y / 4 - y / 100 + y / 400 + offsets[self.month - 1] + self.day) % 7
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
fn pad4(n : Int32) -> String {
  if n < 10 {
    "000\{n}"
  } else if n < 100 {
    "00\{n}"
  } else if n < 1000 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// Formats `DateTime` as `YYYY-MM-DD HH:MM:SS`.
pub fn DateTime::format(self : DateTime) -> String {
  "\{pad4(self.year)}-\{pad2(self.month)}-\{pad2(self.day)} \{pad2(self.hour)}:\{pad2(self.minute)}:\{pad2(self.second)}"
}

///|
pub impl Show for DateTime with fn output(self, logger) {
  logger.write_string(self.format())
}

///|
pub impl Compare for DateTime with fn compare(self, other) {
  if self.year != other.year {
    return self.year.compare(other.year)
  }
  if self.month != other.month {
    return self.month.compare(other.month)
  }
  if self.day != other.day {
    return self.day.compare(other.day)
  }
  if self.hour != other.hour {
    return self.hour.compare(other.hour)
  }
  if self.minute != other.minute {
    return self.minute.compare(other.minute)
  }
  self.second.compare(other.second)
}

///|
/// Advances a DateTime by 1 second. Returns None if year exceeds 2999.
pub fn DateTime::add_second(self : DateTime) -> DateTime? {
  let mut s = self.second + 1
  let mut min = self.minute
  let mut h = self.hour
  let mut d = self.day
  let mut mo = self.month
  let mut y = self.year
  if s >= 60 {
    s = 0
    min += 1
  }
  if min >= 60 {
    min = 0
    h += 1
  }
  if h >= 24 {
    h = 0
    d += 1
  }
  let dim = days_in_month(y, mo)
  if d > dim {
    d = 1
    mo += 1
  }
  if mo > 12 {
    mo = 1
    y += 1
  }
  if y > 2999 {
    return None
  }
  Some({ year: y, month: mo, day: d, hour: h, minute: min, second: s, })
}

///|
/// Moves a DateTime back by 1 second. Returns None if year drops below 1970.
pub fn DateTime::sub_second(self : DateTime) -> DateTime? {
  let mut s = self.second - 1
  let mut min = self.minute
  let mut h = self.hour
  let mut d = self.day
  let mut mo = self.month
  let mut y = self.year
  if s < 0 {
    s = 59
    min -= 1
  }
  if min < 0 {
    min = 59
    h -= 1
  }
  if h < 0 {
    h = 23
    d -= 1
  }
  if d < 1 {
    mo -= 1
    if mo < 1 {
      mo = 12
      y -= 1
      if y < 1970 {
        return None
      }
    }
    d = days_in_month(y, mo)
  }
  Some({ year: y, month: mo, day: d, hour: h, minute: min, second: s, })
}

///|
/// Advances to the start of the next day (00:00:00). Returns None if year > 2999.
fn DateTime::next_day_start(self : DateTime) -> DateTime? {
  let mut d = self.day + 1
  let mut mo = self.month
  let mut y = self.year
  if d > days_in_month(y, mo) {
    d = 1
    mo += 1
  }
  if mo > 12 {
    mo = 1
    y += 1
  }
  if y > 2999 {
    return None
  }
  Some({ year: y, month: mo, day: d, hour: 0, minute: 0, second: 0, })
}

///|
/// Moves to the end of the previous day (23:59:59). Returns None if year < 1970.
fn DateTime::prev_day_end(self : DateTime) -> DateTime? {
  let mut d = self.day - 1
  let mut mo = self.month
  let mut y = self.year
  if d < 1 {
    mo -= 1
    if mo < 1 {
      mo = 12
      y -= 1
      if y < 1970 {
        return None
      }
    }
    d = days_in_month(y, mo)
  }
  Some({ year: y, month: mo, day: d, hour: 23, minute: 59, second: 59, })
}
