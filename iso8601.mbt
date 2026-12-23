///|
/// Parses an ISO-8601 date-time string:
/// - `YYYY-MM-DD` (defaults time to `00:00:00`)
/// - `YYYY-MM-DD HH:MM` / `YYYY-MM-DDTHH:MM` (defaults second to `0`)
/// - `YYYY-MM-DD HH:MM:SS` / `YYYY-MM-DDTHH:MM:SS`
pub fn DateTime::parse_iso8601(s : String) -> Result[DateTime, CronError] {
  let trimmed = trim_ascii(s)
  if trimmed.length() < 10 {
    return Err(InvalidDateTime("too short for ISO-8601 datetime: '\{s}'"))
  }
  let chars = trimmed.to_array()
  let mut split_idx = -1
  for i = 0; i < chars.length(); i = i + 1 {
    if chars[i] == 'T' || chars[i] == 't' || chars[i] == ' ' {
      split_idx = i
      break
    }
  }
  let (date_str, time_str) = if split_idx < 0 {
    (trimmed, "")
  } else {
    let db = StringBuilder()
    for i = 0; i < split_idx; i = i + 1 {
      db.write_char(chars[i])
    }
    let tb = StringBuilder()
    for i = split_idx + 1; i < chars.length(); i = i + 1 {
      tb.write_char(chars[i])
    }
    (db.to_string(), tb.to_string())
  }
  let d_parts = split_by_char(date_str, '-')
  if d_parts.length() != 3 {
    return Err(InvalidDateTime("invalid ISO-8601 date part: '\{date_str}'"))
  }
  let year = match parse_nonneg_int(d_parts[0]) {
    Some(v) => v
    None => return Err(InvalidDateTime("invalid year in '\{s}'"))
  }
  let month = match parse_nonneg_int(d_parts[1]) {
    Some(v) => v
    None => return Err(InvalidDateTime("invalid month in '\{s}'"))
  }
  let day = match parse_nonneg_int(d_parts[2]) {
    Some(v) => v
    None => return Err(InvalidDateTime("invalid day in '\{s}'"))
  }
  if time_str.length() == 0 {
    return DateTime::new(year, month, day, 0, 0, second=0)
  }
  let t_parts = split_by_char(time_str, ':')
  if t_parts.length() < 2 || t_parts.length() > 3 {
    return Err(InvalidDateTime("invalid ISO-8601 time part: '\{time_str}'"))
  }
  let hour = match parse_nonneg_int(t_parts[0]) {
    Some(v) => v
    None => return Err(InvalidDateTime("invalid hour in '\{s}'"))
  }
  let minute = match parse_nonneg_int(t_parts[1]) {
    Some(v) => v
    None => return Err(InvalidDateTime("invalid minute in '\{s}'"))
  }
  let second = if t_parts.length() == 3 {
    match parse_nonneg_int(t_parts[2]) {
      Some(v) => v
      None => return Err(InvalidDateTime("invalid second in '\{s}'"))
    }
  } else {
    0
  }
  DateTime::new(year, month, day, hour, minute, second~)
}

///|
/// Parses an ISO-8601 zoned timestamp such as
/// `"2026-12-23T21:30:00+08:00"`, `"2026-12-23T13:30:00Z"`, or `"2026-12-23T08:00:00-05:00"`.
pub fn ZonedDateTime::parse_iso8601(
  s : String,
) -> Result[ZonedDateTime, CronError] {
  let trimmed = trim_ascii(s)
  let chars = trimmed.to_array()
  if chars.length() < 11 {
    return Err(InvalidDateTime("invalid zoned ISO-8601 timestamp: '\{s}'"))
  }
  // Find timezone suffix starting after position 10 (past YYYY-MM-DD)
  let mut tz_idx = -1
  for i = 10; i < chars.length(); i = i + 1 {
    let ch = chars[i]
    if ch == 'Z' || ch == 'z' || ch == '+' || ch == '-' {
      tz_idx = i
      break
    }
  }
  if tz_idx < 0 {
    return Err(InvalidTimeZone("missing timezone offset in '\{s}'"))
  }
  let dt_sb = StringBuilder()
  for i = 0; i < tz_idx; i = i + 1 {
    dt_sb.write_char(chars[i])
  }
  let tz_sb = StringBuilder()
  for i = tz_idx; i < chars.length(); i = i + 1 {
    tz_sb.write_char(chars[i])
  }
  let dt = match DateTime::parse_iso8601(dt_sb.to_string()) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  let tz = match TimeZone::parse(tz_sb.to_string()) {
    Ok(t) => t
    Err(e) => return Err(e)
  }
  Ok({ local_time: dt, tz, })
}
