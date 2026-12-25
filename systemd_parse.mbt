///|
/// Converts a systemd field token (`09..17`, `00/15`, `*`) into Cron token syntax (`9-17`, `0/15`, `*`).
fn normalize_systemd_field(token : String) -> String {
  let t = trim_ascii(token)
  if t == "*" {
    return "*"
  }
  // Replace `..` with `-`
  let replaced = replace_all_substring(t, "..", "-")
  // Strip leading zeros on numeric atoms so `09` -> `9`, `00/15` -> `0/15`
  let comma_items = split_by_char(replaced, ',')
  let norm_items : Array[String] = []
  for item in comma_items {
    let slash_parts = split_by_char(item, '/')
    let base = slash_parts[0]
    let dash_parts = split_by_char(base, '-')
    let norm_base = if dash_parts.length() == 2 {
      let a = match parse_nonneg_int(dash_parts[0]) {
        Some(v) => "\{v}"
        None => dash_parts[0]
      }
      let b = match parse_nonneg_int(dash_parts[1]) {
        Some(v) => "\{v}"
        None => dash_parts[1]
      }
      "\{a}-\{b}"
    } else {
      match parse_nonneg_int(base) {
        Some(v) => "\{v}"
        None => base
      }
    }
    if slash_parts.length() == 2 {
      norm_items.push("\{norm_base}/\{slash_parts[1]}")
    } else {
      norm_items.push(norm_base)
    }
  }
  join_strings(norm_items, ",")
}

///|
fn normalize_systemd_dow(token : String) -> Result[String, CronError] {
  let replaced = replace_all_substring(trim_ascii(token), "..", "-")
  // Validate by parsing as a day_of_week field
  match parse_field("day_of_week", replaced, 0, 6, false, true, false) {
    Ok(f) => Ok(f.to_canonical_string())
    Err(e) => Err(e)
  }
}

///|
/// Parses a Linux `systemd.timer` `OnCalendar=` specification (with or without
/// a leading `"OnCalendar="` prefix) into a `CronExpr`.
///
/// Supports shorthands (`minutely`, `hourly`, `daily`, `weekly`, `monthly`, `quarterly`,
/// `semiannually`, `yearly`) and full calendar specs (`Mon..Fri *-*-* 09:30:00`,
/// `*-*-* *:00/15:00`, `2028..2030-01-01 12:00:00`).
pub fn parse_systemd_on_calendar(spec : String) -> Result[CronExpr, CronError] {
  let trimmed = trim_ascii(spec)
  if trimmed.length() == 0 {
    return Err(EmptyExpression)
  }
  let body = if to_ascii_upper(trimmed).has_prefix("ONCALENDAR=") {
    let chars = trimmed.to_array()
    let sb = StringBuilder()
    for i = 11; i < chars.length(); i = i + 1 {
      sb.write_char(chars[i])
    }
    trim_ascii(sb.to_string())
  } else {
    trimmed
  }
  match to_ascii_upper(body) {
    "MINUTELY" => return parse("* * * * *")
    "HOURLY" => return parse("0 * * * *")
    "DAILY" => return parse("0 0 * * *")
    "WEEKLY" => return parse("0 0 * * 1")
    "MONTHLY" => return parse("0 0 1 * *")
    "QUARTERLY" => return parse("0 0 1 1,4,7,10 *")
    "SEMIANNUALLY" => return parse("0 0 1 1,7 *")
    "YEARLY" | "ANNUALLY" => return parse("0 0 1 1 *")
    _ => ()
  }
  let tokens = split_whitespace(body)
  let (dow_str, date_str, time_str) = if tokens.length() == 3 {
    let d = match normalize_systemd_dow(tokens[0]) {
      Ok(s) => s
      Err(e) => return Err(e)
    }
    (d, tokens[1], tokens[2])
  } else if tokens.length() == 2 {
    // Either `<dow> <date>` or `<date> <time>`
    if tokens[1].contains(":") {
      ("*", tokens[0], tokens[1])
    } else {
      let d = match normalize_systemd_dow(tokens[0]) {
        Ok(s) => s
        Err(e) => return Err(e)
      }
      (d, tokens[1], "00:00:00")
    }
  } else if tokens.length() == 1 && tokens[0].contains("-") {
    ("*", tokens[0], "00:00:00")
  } else {
    return Err(InvalidFieldValue("systemd", spec))
  }
  // Split date `YYYY-MM-DD` while respecting `..` inside year/month/day!
  let date_parts = split_by_char(date_str, '-')
  if date_parts.length() != 3 {
    return Err(InvalidFieldValue("systemd", date_str))
  }
  let yr_s = normalize_systemd_field(date_parts[0])
  let mo_s = normalize_systemd_field(date_parts[1])
  let dom_s = normalize_systemd_field(date_parts[2])
  let time_parts = split_by_char(time_str, ':')
  if time_parts.length() < 2 || time_parts.length() > 3 {
    return Err(InvalidFieldValue("systemd", time_str))
  }
  let hr_s = normalize_systemd_field(time_parts[0])
  let min_s = normalize_systemd_field(time_parts[1])
  let sec_s = if time_parts.length() == 3 {
    normalize_systemd_field(time_parts[2])
  } else {
    "0"
  }
  if yr_s != "*" {
    parse("\{sec_s} \{min_s} \{hr_s} \{dom_s} \{mo_s} \{dow_str} \{yr_s}")
  } else if sec_s != "0" {
    parse("\{sec_s} \{min_s} \{hr_s} \{dom_s} \{mo_s} \{dow_str}")
  } else {
    parse("\{min_s} \{hr_s} \{dom_s} \{mo_s} \{dow_str}")
  }
}
