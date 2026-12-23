///|
fn parse_hhmm(token : String) -> (Int32, Int32)? {
  let parts = split_by_char(token, ':')
  if parts.length() != 2 {
    return None
  }
  match (parse_nonneg_int(parts[0]), parse_nonneg_int(parts[1])) {
    (Some(h), Some(m)) =>
      if h >= 0 && h <= 23 && m >= 0 && m <= 59 {
        Some((h, m))
      } else {
        None
      }
    _ => None
  }
}

///|
fn parse_english_weekday(word : String) -> Int32? {
  match to_ascii_upper(word) {
    "SUNDAY" | "SUN" => Some(0)
    "MONDAY" | "MON" => Some(1)
    "TUESDAY" | "TUE" => Some(2)
    "WEDNESDAY" | "WED" => Some(3)
    "THURSDAY" | "THU" => Some(4)
    "FRIDAY" | "FRI" => Some(5)
    "SATURDAY" | "SAT" => Some(6)
    _ => None
  }
}

///|
fn parse_chinese_weekday(s : String) -> Int32? {
  match s {
    "周日" | "星期日" | "星期天" => Some(0)
    "周一" | "星期一" => Some(1)
    "周二" | "星期二" => Some(2)
    "周三" | "星期三" => Some(3)
    "周四" | "星期四" => Some(4)
    "周五" | "星期五" => Some(5)
    "周六" | "星期六" => Some(6)
    _ => None
  }
}

///|
/// Parses common English and Chinese natural-language schedule phrases into a `CronExpr`.
///
/// Supported examples:
/// - English: `"every minute"`, `"every 5 minutes"`, `"every hour"`, `"every 2 hours"`,
///   `"every day at 09:30"`, `"every weekday at 09:00"`, `"every weekend at 10:00"`,
///   `"every monday at 08:30"`, `"last day of month at 23:00"`
/// - Chinese: `"每分钟"`, `"每 5 分钟"`, `"每小时"`, `"每 2 小时"`,
///   `"每天 09:30"`, `"每工作日 09:00"`, `"每周末 10:00"`,
///   `"每周一 08:30"`, `"每月最后一天 23:00"`
pub fn from_natural(phrase : String) -> Result[CronExpr, CronError] {
  let trimmed = trim_ascii(phrase)
  if trimmed.length() == 0 {
    return Err(EmptyExpression)
  }
  // Chinese quick patterns
  if trimmed == "每分钟" {
    return parse("* * * * *")
  }
  if trimmed == "每秒" {
    return parse("* * * * * *")
  }
  if trimmed == "每小时" {
    return parse("0 * * * *")
  }
  if trimmed == "每天" {
    return parse("0 0 * * *")
  }
  let tokens = split_whitespace(trimmed)
  // Chinese: "每天 09:30" / "每工作日 09:00" / "每周末 10:00" / "每周一 08:30" / "每月最后一天 23:00"
  if tokens.length() == 2 {
    match parse_hhmm(tokens[1]) {
      Some((h, m)) => {
        if tokens[0] == "每天" {
          return parse("\{m} \{h} * * *")
        }
        if tokens[0] == "每工作日" {
          return parse("\{m} \{h} * * 1-5")
        }
        if tokens[0] == "每周末" {
          return parse("\{m} \{h} * * 0,6")
        }
        if tokens[0] == "每月最后一天" {
          return parse("\{m} \{h} L * *")
        }
        match strip_prefix_str(tokens[0], "每") {
          Some(wd_str) =>
            match parse_chinese_weekday(wd_str) {
              Some(dow) => return parse("\{m} \{h} * * \{dow}")
              None => ()
            }
          None => ()
        }
      }
      None => ()
    }
  }
  // Chinese: "每 5 分钟" / "每 2 小时" / "每 10 秒"
  if tokens.length() == 3 && tokens[0] == "每" {
    match parse_nonneg_int(tokens[1]) {
      Some(n) => {
        if tokens[2] == "分钟" || tokens[2] == "分" {
          return parse("*/\{n} * * * *")
        }
        if tokens[2] == "小时" || tokens[2] == "时" {
          return parse("0 */\{n} * * *")
        }
        if tokens[2] == "秒" {
          return parse("*/\{n} * * * * *")
        }
      }
      None => ()
    }
  }
  // English patterns (case-insensitive)
  let up = tokens.map(to_ascii_upper)
  if up == ["EVERY", "MINUTE"] {
    return parse("* * * * *")
  }
  if up == ["EVERY", "SECOND"] {
    return parse("* * * * * *")
  }
  if up == ["EVERY", "HOUR"] {
    return parse("0 * * * *")
  }
  if up == ["EVERY", "DAY"] {
    return parse("0 0 * * *")
  }
  // "every N seconds/minutes/hours"
  if up.length() == 3 && up[0] == "EVERY" {
    match parse_nonneg_int(up[1]) {
      Some(n) =>
        match up[2] {
          "SECOND" | "SECONDS" => return parse("*/\{n} * * * * *")
          "MINUTE" | "MINUTES" => return parse("*/\{n} * * * *")
          "HOUR" | "HOURS" => return parse("0 */\{n} * * *")
          _ => ()
        }
      None => ()
    }
  }
  // "every day/weekday/weekend/<weekday> at HH:MM"
  if up.length() == 4 && up[0] == "EVERY" && up[2] == "AT" {
    match parse_hhmm(up[3]) {
      Some((h, m)) => {
        if up[1] == "DAY" {
          return parse("\{m} \{h} * * *")
        }
        if up[1] == "WEEKDAY" {
          return parse("\{m} \{h} * * 1-5")
        }
        if up[1] == "WEEKEND" {
          return parse("\{m} \{h} * * 0,6")
        }
        match parse_english_weekday(up[1]) {
          Some(dow) => return parse("\{m} \{h} * * \{dow}")
          None => ()
        }
      }
      None => ()
    }
  }
  // "last day of month at HH:MM"
  if up.length() == 6 &&
    up[0] == "LAST" &&
    up[1] == "DAY" &&
    up[2] == "OF" &&
    up[3] == "MONTH" &&
    up[4] == "AT" {
    match parse_hhmm(up[5]) {
      Some((h, m)) => return parse("\{m} \{h} L * *")
      None => ()
    }
  }
  Err(InvalidFieldValue("natural", phrase))
}
