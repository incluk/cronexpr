///|
/// Fixed UTC offset time zone (e.g. UTC, +08:00, -05:00, +05:30).
#derive(Eq, Debug)
pub struct TimeZone {
  /// Offset from UTC in minutes, in the range [-720, +840] (-12:00 to +14:00).
  offset_minutes : Int32
}

///|
/// Returns the UTC time zone (+00:00).
pub fn TimeZone::utc() -> TimeZone {
  { offset_minutes: 0, }
}

///|
/// Creates a time zone from signed hour and minute offsets.
/// For negative offsets, pass negative hours (e.g., `from_offset(-5, minutes=30)` => `-05:30`).
pub fn TimeZone::from_offset(
  hours : Int32,
  minutes~ : Int32 = 0,
) -> Result[TimeZone, CronError] {
  if minutes < 0 || minutes > 59 {
    return Err(
      InvalidTimeZone("offset minutes must be in 0..59, got \{minutes}"),
    )
  }
  let total = if hours < 0 {
    hours * 60 - minutes
  } else {
    hours * 60 + minutes
  }
  if total < -720 || total > 840 {
    return Err(
      InvalidTimeZone(
        "timezone offset out of range [-12:00, +14:00], got \{total} minutes",
      ),
    )
  }
  Ok({ offset_minutes: total, })
}

///|
/// Parses a time zone string such as `"Z"`, `"UTC"`, `"CST"`, `"JST"`, `"EST"`, `"PST"`,
/// `"+08:00"`, `"-05:00"`, `"+05:30"`, `"UTC+8"`, `"UTC-5"`, `"+0800"`.
pub fn TimeZone::parse(s : String) -> Result[TimeZone, CronError] {
  let upper = to_ascii_upper(s)
  match upper {
    "Z" | "UTC" | "GMT" => return Ok({ offset_minutes: 0, })
    "CST" | "BJT" | "HKT" | "SGT" => return Ok({ offset_minutes: 480, })
    "JST" | "KST" => return Ok({ offset_minutes: 540, })
    "IST" => return Ok({ offset_minutes: 330, })
    "CET" => return Ok({ offset_minutes: 60, })
    "CEST" => return Ok({ offset_minutes: 120, })
    "EST" => return Ok({ offset_minutes: -300, })
    "EDT" => return Ok({ offset_minutes: -240, })
    "PST" => return Ok({ offset_minutes: -480, })
    "PDT" => return Ok({ offset_minutes: -420, })
    _ => ()
  }
  let body = match strip_prefix_str(upper, "UTC") {
    Some(rest) => rest
    None =>
      match strip_prefix_str(upper, "GMT") {
        Some(rest) => rest
        None => upper
      }
  }
  let chars = body.to_array()
  if chars.length() < 2 {
    return Err(InvalidTimeZone("unrecognized timezone '\{s}'"))
  }
  let sign = if chars[0] == '+' {
    1
  } else if chars[0] == '-' {
    -1
  } else {
    return Err(
      InvalidTimeZone("timezone offset must start with + or -: '\{s}'"),
    )
  }
  let sb = StringBuilder()
  for i = 1; i < chars.length(); i = i + 1 {
    sb.write_char(chars[i])
  }
  let rest = sb.to_string()
  let colon_parts = split_by_char(rest, ':')
  let (h, m) = if colon_parts.length() == 2 {
    let hv = match parse_nonneg_int(colon_parts[0]) {
      Some(v) => v
      None => return Err(InvalidTimeZone("invalid hours in '\{s}'"))
    }
    let mv = match parse_nonneg_int(colon_parts[1]) {
      Some(v) => v
      None => return Err(InvalidTimeZone("invalid minutes in '\{s}'"))
    }
    (hv, mv)
  } else if colon_parts.length() == 1 {
    if rest.length() == 4 {
      let rc = rest.to_array()
      let hs = StringBuilder()
      hs.write_char(rc[0])
      hs.write_char(rc[1])
      let ms = StringBuilder()
      ms.write_char(rc[2])
      ms.write_char(rc[3])
      let hv = match parse_nonneg_int(hs.to_string()) {
        Some(v) => v
        None => return Err(InvalidTimeZone("invalid hours in '\{s}'"))
      }
      let mv = match parse_nonneg_int(ms.to_string()) {
        Some(v) => v
        None => return Err(InvalidTimeZone("invalid minutes in '\{s}'"))
      }
      (hv, mv)
    } else {
      let hv = match parse_nonneg_int(rest) {
        Some(v) => v
        None => return Err(InvalidTimeZone("invalid offset '\{s}'"))
      }
      (hv, 0)
    }
  } else {
    return Err(InvalidTimeZone("invalid timezone '\{s}'"))
  }
  if m > 59 {
    return Err(InvalidTimeZone("offset minutes must be in 0..59 in '\{s}'"))
  }
  let total = sign * (h * 60 + m)
  if total < -720 || total > 840 {
    return Err(InvalidTimeZone("offset out of range [-12:00, +14:00]: '\{s}'"))
  }
  Ok({ offset_minutes: total, })
}

///|
/// Returns the offset from UTC in minutes.
pub fn TimeZone::offset_minutes(self : TimeZone) -> Int32 {
  self.offset_minutes
}

///|
/// Formats the time zone offset in ISO-8601 style (e.g. `Z`, `+08:00`, `-05:00`).
pub fn TimeZone::format(self : TimeZone) -> String {
  if self.offset_minutes == 0 {
    return "Z"
  }
  let sign = if self.offset_minutes < 0 { "-" } else { "+" }
  let abs_m = if self.offset_minutes < 0 {
    -self.offset_minutes
  } else {
    self.offset_minutes
  }
  let h = abs_m / 60
  let m = abs_m % 60
  "\{sign}\{pad2(h)}:\{pad2(m)}"
}

///|
pub impl Show for TimeZone with fn output(self, logger) {
  logger.write_string(self.format())
}

///|
/// Converts a Gregorian date (year >= 1970) to days since 1970-01-01
/// using Howard Hinnant's civil-from-days algorithm.
fn days_from_civil(year : Int32, month : Int32, day : Int32) -> Int64 {
  let y = if month <= 2 { year - 1 } else { year }
  let era = y / 400
  let yoe = y - era * 400
  let mp = if month > 2 { month - 3 } else { month + 9 }
  let doy = (153 * mp + 2) / 5 + day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  (era * 146097 + doe - 719468).to_int64()
}

///|
/// Converts days since 1970-01-01 (z >= 0) back to `(year, month, day)`.
fn civil_from_days(z : Int64) -> (Int32, Int32, Int32) {
  let z0 = z + 719468L
  let era = z0 / 146097L
  let doe = z0 - era * 146097L
  let yoe = (doe - doe / 1460L + doe / 36524L - doe / 146096L) / 365L
  let y = yoe + era * 400L
  let doy = doe - (365L * yoe + yoe / 4L - yoe / 100L)
  let mp = (5L * doy + 2L) / 153L
  let d = doy - (153L * mp + 2L) / 5L + 1L
  let m = if mp < 10L { mp + 3L } else { mp - 9L }
  let final_y = if m <= 2L { y + 1L } else { y }
  (final_y.to_int(), m.to_int(), d.to_int())
}

///|
/// Converts this `DateTime` (treated as UTC) to Unix epoch seconds since 1970-01-01 00:00:00.
pub fn DateTime::to_unix_seconds(self : DateTime) -> Int64 {
  let days = days_from_civil(self.year, self.month, self.day)
  days * 86400L +
  self.hour.to_int64() * 3600L +
  self.minute.to_int64() * 60L +
  self.second.to_int64()
}

///|
/// Constructs a `DateTime` from Unix epoch seconds (1970-01-01 00:00:00 to 2999-12-31 23:59:59).
pub fn DateTime::from_unix_seconds(ts : Int64) -> Result[DateTime, CronError] {
  if ts < 0L {
    return Err(InvalidDateTime("unix timestamp must be >= 0, got \{ts}"))
  }
  let days = ts / 86400L
  let rem = (ts % 86400L).to_int()
  let hour = rem / 3600
  let minute = rem % 3600 / 60
  let second = rem % 60
  let (year, month, day) = civil_from_days(days)
  if year > 2999 {
    return Err(InvalidDateTime("unix timestamp exceeds year 2999"))
  }
  Ok({ year, month, day, hour, minute, second, })
}

///|
/// Returns the signed difference in seconds (`self - other`).
pub fn DateTime::diff_seconds(self : DateTime, other : DateTime) -> Int64 {
  self.to_unix_seconds() - other.to_unix_seconds()
}

///|
/// Returns a new `DateTime` shifted by `delta_seconds` (positive or negative).
pub fn DateTime::add_seconds(
  self : DateTime,
  delta_seconds : Int64,
) -> Result[DateTime, CronError] {
  DateTime::from_unix_seconds(self.to_unix_seconds() + delta_seconds)
}

///|
/// A `DateTime` paired with a `TimeZone`.
#derive(Eq, Debug)
pub struct ZonedDateTime {
  local_time : DateTime
  tz : TimeZone
}

///|
/// Creates a `ZonedDateTime`.
pub fn ZonedDateTime::new(
  local_time : DateTime,
  tz : TimeZone,
) -> ZonedDateTime {
  { local_time, tz, }
}

///|
/// Returns the wall-clock `DateTime` in this object's time zone.
pub fn ZonedDateTime::local_time(self : ZonedDateTime) -> DateTime {
  self.local_time
}

///|
/// Returns the `TimeZone` of this `ZonedDateTime`.
pub fn ZonedDateTime::tz(self : ZonedDateTime) -> TimeZone {
  self.tz
}

///|
/// Converts this `ZonedDateTime` to Unix epoch seconds (instant in UTC).
pub fn ZonedDateTime::to_unix_seconds(self : ZonedDateTime) -> Int64 {
  self.local_time.to_unix_seconds() - self.tz.offset_minutes.to_int64() * 60L
}

///|
/// Converts this `ZonedDateTime` to UTC.
pub fn ZonedDateTime::to_utc(
  self : ZonedDateTime,
) -> Result[DateTime, CronError] {
  DateTime::from_unix_seconds(self.to_unix_seconds())
}

///|
/// Converts the same instant into another `TimeZone`.
pub fn ZonedDateTime::with_tz(
  self : ZonedDateTime,
  target : TimeZone,
) -> Result[ZonedDateTime, CronError] {
  let utc_ts = self.to_unix_seconds()
  let target_local_ts = utc_ts + target.offset_minutes.to_int64() * 60L
  match DateTime::from_unix_seconds(target_local_ts) {
    Ok(dt) => Ok({ local_time: dt, tz: target, })
    Err(e) => Err(e)
  }
}

///|
/// Formats as ISO-8601 timestamp: `YYYY-MM-DDTHH:MM:SS+08:00` (or `Z` for UTC).
pub fn ZonedDateTime::format(self : ZonedDateTime) -> String {
  let dt = self.local_time
  "\{pad4(dt.year)}-\{pad2(dt.month)}-\{pad2(dt.day)}T\{pad2(dt.hour)}:\{pad2(dt.minute)}:\{pad2(dt.second)}\{self.tz.format()}"
}

///|
pub impl Show for ZonedDateTime with fn output(self, logger) {
  logger.write_string(self.format())
}

///|
/// Computes the next trigger time evaluated in `after.tz()`.
pub fn CronExpr::next_in_tz(
  self : CronExpr,
  after : ZonedDateTime,
) -> ZonedDateTime? {
  match self.next(after.local_time) {
    Some(dt) => Some({ local_time: dt, tz: after.tz, })
    None => None
  }
}

///|
/// Computes up to `count` upcoming trigger times evaluated in `after.tz()`.
pub fn CronExpr::next_n_in_tz(
  self : CronExpr,
  after : ZonedDateTime,
  count : Int32,
) -> Array[ZonedDateTime] {
  self
  .next_n(after.local_time, count)
  .map(fn(dt) { { local_time: dt, tz: after.tz, } })
}

///|
/// Computes the previous trigger time evaluated in `before.tz()`.
pub fn CronExpr::prev_in_tz(
  self : CronExpr,
  before : ZonedDateTime,
) -> ZonedDateTime? {
  match self.prev(before.local_time) {
    Some(dt) => Some({ local_time: dt, tz: before.tz, })
    None => None
  }
}
