///|
fn parse_rrule_byday_item(item : String) -> Result[String, CronError] {
  let u = to_ascii_upper(trim_ascii(item))
  if u.length() < 2 {
    return Err(InvalidFieldValue("rrule", item))
  }
  let chars = u.to_array()
  let n = chars.length()
  let code_sb = StringBuilder()
  code_sb.write_char(chars[n - 2])
  code_sb.write_char(chars[n - 1])
  let dow = match code_sb.to_string() {
    "SU" => 0
    "MO" => 1
    "TU" => 2
    "WE" => 3
    "TH" => 4
    "FR" => 5
    "SA" => 6
    _ => return Err(InvalidFieldValue("rrule", item))
  }
  if n == 2 {
    return Ok("\{dow}")
  }
  let prefix_sb = StringBuilder()
  for i = 0; i < n - 2; i = i + 1 {
    prefix_sb.write_char(chars[i])
  }
  let prefix = prefix_sb.to_string()
  if prefix == "-1" {
    return Ok("\{dow}L")
  }
  let clean_p = match strip_prefix_str(prefix, "+") {
    Some(rest) => rest
    None => prefix
  }
  match parse_nonneg_int(clean_p) {
    Some(nth) if nth >= 1 && nth <= 5 => Ok("\{dow}#\{nth}")
    _ => Err(InvalidFieldValue("rrule", item))
  }
}

///|
fn parse_rrule_bymonthday_item(item : String) -> Result[String, CronError] {
  let t = trim_ascii(item)
  if t == "-1" {
    return Ok("L")
  }
  match strip_prefix_str(t, "-") {
    Some(neg_rest) =>
      match parse_nonneg_int(neg_rest) {
        Some(v) if v >= 2 && v <= 31 => Ok("L-\{v - 1}")
        _ => Err(InvalidFieldValue("rrule", item))
      }
    None =>
      match parse_nonneg_int(t) {
        Some(v) if v >= 1 && v <= 31 => Ok("\{v}")
        _ => Err(InvalidFieldValue("rrule", item))
      }
  }
}

///|
/// Parses an RFC 5545 `RRULE` string (with or without a leading `"RRULE:"` prefix)
/// into a `CronExpr`.
///
/// Supports `FREQ` (`SECONDLY`, `MINUTELY`, `HOURLY`, `DAILY`, `WEEKLY`, `MONTHLY`, `YEARLY`),
/// `INTERVAL`, `BYSECOND`, `BYMINUTE`, `BYHOUR`, `BYDAY` (including `2MO`, `-1FR`),
/// `BYMONTHDAY` (including `-1` -> `L`, `-3` -> `L-2`), and `BYMONTH`.
pub fn parse_rrule(rrule : String) -> Result[CronExpr, CronError] {
  let trimmed = trim_ascii(rrule)
  if trimmed.length() == 0 {
    return Err(EmptyExpression)
  }
  let body = if to_ascii_upper(trimmed).has_prefix("RRULE:") {
    let chars = trimmed.to_array()
    let sb = StringBuilder()
    for i = 6; i < chars.length(); i = i + 1 {
      sb.write_char(chars[i])
    }
    trim_ascii(sb.to_string())
  } else {
    trimmed
  }
  let pairs = split_by_char(body, ';')
  let mut freq = ""
  let mut interval = 1
  let mut bysecond : String? = None
  let mut byminute : String? = None
  let mut byhour : String? = None
  let mut byday : String? = None
  let mut bymonthday : String? = None
  let mut bymonth : String? = None
  for pair in pairs {
    let p = trim_ascii(pair)
    if p.length() == 0 {
      continue
    }
    let kv = split_by_char(p, '=')
    if kv.length() != 2 {
      return Err(InvalidFieldValue("rrule", p))
    }
    let k = to_ascii_upper(trim_ascii(kv[0]))
    let v = trim_ascii(kv[1])
    if v.length() == 0 {
      return Err(InvalidFieldValue("rrule", p))
    }
    match k {
      "FREQ" => freq = to_ascii_upper(v)
      "INTERVAL" =>
        match parse_nonneg_int(v) {
          Some(n) if n > 0 => interval = n
          _ => return Err(InvalidFieldValue("rrule", p))
        }
      "BYSECOND" => bysecond = Some(v)
      "BYMINUTE" => byminute = Some(v)
      "BYHOUR" => byhour = Some(v)
      "BYMONTH" => bymonth = Some(v)
      "BYDAY" => {
        let items = split_by_char(v, ',')
        let mapped : Array[String] = []
        for it in items {
          match parse_rrule_byday_item(it) {
            Ok(s) => mapped.push(s)
            Err(e) => return Err(e)
          }
        }
        byday = Some(join_strings(mapped, ","))
      }
      "BYMONTHDAY" => {
        let items = split_by_char(v, ',')
        let mapped : Array[String] = []
        for it in items {
          match parse_rrule_bymonthday_item(it) {
            Ok(s) => mapped.push(s)
            Err(e) => return Err(e)
          }
        }
        bymonthday = Some(join_strings(mapped, ","))
      }
      _ =>
        return Err(InvalidFieldValue("rrule", "unsupported RRULE key '\{k}'"))
    }
  }
  if freq.length() == 0 {
    return Err(InvalidFieldValue("rrule", "missing required FREQ"))
  }
  let mut sec = match bysecond {
    Some(s) => s
    None => "0"
  }
  let mut min = match byminute {
    Some(s) => s
    None => "0"
  }
  let mut hr = match byhour {
    Some(s) => s
    None => "0"
  }
  let mut dom = match bymonthday {
    Some(s) => s
    None => "*"
  }
  let mut mon = match bymonth {
    Some(s) => s
    None => "*"
  }
  let dow = match byday {
    Some(s) => s
    None => "*"
  }
  let mut need_seconds = match bysecond {
    Some(s) => s != "0"
    None => false
  }
  match freq {
    "SECONDLY" => {
      need_seconds = true
      if bysecond is None {
        sec = if interval > 1 { "*/\{interval}" } else { "*" }
      }
      if byminute is None {
        min = "*"
      }
      if byhour is None {
        hr = "*"
      }
    }
    "MINUTELY" => {
      if byminute is None {
        min = if interval > 1 { "*/\{interval}" } else { "*" }
      }
      if byhour is None {
        hr = "*"
      }
    }
    "HOURLY" =>
      if byhour is None {
        hr = if interval > 1 { "*/\{interval}" } else { "*" }
      }
    "DAILY" => if interval > 1 && bymonthday is None { dom = "*/\{interval}" }
    "WEEKLY" =>
      if interval > 1 {
        return Err(
          InvalidFieldValue(
            "rrule", "WEEKLY with INTERVAL > 1 cannot be represented in stateless Cron",
          ),
        )
      }
    "MONTHLY" => {
      if interval > 1 && bymonth is None {
        mon = "*/\{interval}"
      }
      if bymonthday is None && byday is None {
        dom = "1"
      }
    }
    "YEARLY" => {
      if interval > 1 {
        return Err(
          InvalidFieldValue(
            "rrule", "YEARLY with INTERVAL > 1 requires multi-year field",
          ),
        )
      }
      if bymonth is None {
        mon = "1"
      }
      if bymonthday is None && byday is None {
        dom = "1"
      }
    }
    _ => return Err(InvalidFieldValue("rrule", "unknown FREQ '\{freq}'"))
  }
  if need_seconds {
    parse("\{sec} \{min} \{hr} \{dom} \{mon} \{dow}")
  } else {
    parse("\{min} \{hr} \{dom} \{mon} \{dow}")
  }
}
