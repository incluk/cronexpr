///|
/// Detected input dialect returned by `parse_auto`.
#derive(Eq, Debug)
pub(all) enum DetectedFormat {
  Macro
  Standard5
  Extended6
  Quartz7
  AwsEventBridge
  JenkinsHashed
  RRule
  SystemdCalendar
  NaturalLanguage
}

///|
pub impl Show for DetectedFormat with fn output(self, logger) {
  match self {
    Macro => logger.write_string("Macro")
    Standard5 => logger.write_string("Standard5")
    Extended6 => logger.write_string("Extended6")
    Quartz7 => logger.write_string("Quartz7")
    AwsEventBridge => logger.write_string("AwsEventBridge")
    JenkinsHashed => logger.write_string("JenkinsHashed")
    RRule => logger.write_string("RRule")
    SystemdCalendar => logger.write_string("SystemdCalendar")
    NaturalLanguage => logger.write_string("NaturalLanguage")
  }
}

///|
/// Shifts an AWS EventBridge day-of-week token (`1=SUN..7=SAT`) back to standard `0=SUN..6=SAT`.
fn unshift_aws_dow_token(token : String) -> String {
  let upper = to_ascii_upper(token)
  if upper == "*" || upper == "?" {
    return upper
  }
  let items = split_by_char(upper, ',')
  let out : Array[String] = []
  for item in items {
    // Handle d#n
    let hash_parts = split_by_char(item, '#')
    if hash_parts.length() == 2 {
      let d_str = match parse_nonneg_int(hash_parts[0]) {
        Some(v) if v >= 1 && v <= 7 => "\{v - 1}"
        _ => hash_parts[0]
      }
      out.push("\{d_str}#\{hash_parts[1]}")
      continue
    }
    // Handle dL
    match strip_suffix_char(item, 'L') {
      Some(rest) if rest.length() > 0 => {
        let d_str = match parse_nonneg_int(rest) {
          Some(v) if v >= 1 && v <= 7 => "\{v - 1}"
          _ => rest
        }
        out.push("\{d_str}L")
        continue
      }
      _ => ()
    }
    // Handle range a-b
    let dash_parts = split_by_char(item, '-')
    if dash_parts.length() == 2 {
      let a_str = match parse_nonneg_int(dash_parts[0]) {
        Some(v) if v >= 1 && v <= 7 => "\{v - 1}"
        _ => dash_parts[0]
      }
      let b_str = match parse_nonneg_int(dash_parts[1]) {
        Some(v) if v >= 1 && v <= 7 => "\{v - 1}"
        _ => dash_parts[1]
      }
      out.push("\{a_str}-\{b_str}")
      continue
    }
    // Single number
    match parse_nonneg_int(item) {
      Some(v) if v >= 1 && v <= 7 => out.push("\{v - 1}")
      _ => out.push(item)
    }
  }
  join_strings(out, ",")
}

///|
/// Parses an AWS EventBridge schedule expression `cron(min hour dom month dow year)`
/// (where DOW uses `1=SUN..7=SAT`) into a standard `CronExpr`.
pub fn parse_aws_eventbridge(input : String) -> Result[CronExpr, CronError] {
  let trimmed = trim_ascii(input)
  let upper = to_ascii_upper(trimmed)
  let body = match strip_prefix_str(upper, "CRON(") {
    Some(rest) =>
      match strip_suffix_char(rest, ')') {
        Some(inner) => trim_ascii(inner)
        None => return Err(InvalidFieldValue("aws", input))
      }
    None => return Err(InvalidFieldValue("aws", input))
  }
  let tokens = split_whitespace(body)
  if tokens.length() != 6 {
    return Err(InvalidFieldCount(tokens.length()))
  }
  let std_dow = unshift_aws_dow_token(tokens[4])
  let yr = tokens[5]
  if yr == "*" {
    parse("\{tokens[0]} \{tokens[1]} \{tokens[2]} \{tokens[3]} \{std_dow}")
  } else {
    parse(
      "0 \{tokens[0]} \{tokens[1]} \{tokens[2]} \{tokens[3]} \{std_dow} \{yr}",
    )
  }
}

///|
/// Universal auto-detecting schedule parser supporting:
/// - AWS EventBridge `cron(...)`
/// - `@macros`
/// - Jenkins `H`-hashed Cron (seeded by `seed_key`)
/// - Standard 5-field, Extended 6-field, and Quartz 7-field Cron
/// - Bilingual English/Chinese natural-language phrases
pub fn parse_auto(
  input : String,
  seed_key~ : String = "default",
) -> Result[(DetectedFormat, CronExpr), CronError] {
  let trimmed = trim_ascii(input)
  if trimmed.length() == 0 {
    return Err(EmptyExpression)
  }
  let upper = to_ascii_upper(trimmed)
  if upper.has_prefix("CRON(") {
    match parse_aws_eventbridge(trimmed) {
      Ok(e) => return Ok((AwsEventBridge, e))
      Err(err) => return Err(err)
    }
  }
  if upper.has_prefix("RRULE:") || upper.has_prefix("FREQ=") {
    match parse_rrule(trimmed) {
      Ok(e) => return Ok((RRule, e))
      Err(err) => return Err(err)
    }
  }
  if upper.has_prefix("ONCALENDAR=") ||
    trimmed.contains("*-") ||
    trimmed.contains("..") {
    match parse_systemd_on_calendar(trimmed) {
      Ok(e) => return Ok((SystemdCalendar, e))
      Err(err) => return Err(err)
    }
  }
  if trimmed.has_prefix("@") {
    match parse(trimmed) {
      Ok(e) => return Ok((Macro, e))
      Err(err) => return Err(err)
    }
  }
  let tokens = split_whitespace(trimmed)
  // Check Jenkins H tokens
  let mut has_h = false
  for tok in tokens {
    let tu = to_ascii_upper(tok)
    if tu == "H" || tu.has_prefix("H/") || tu.has_prefix("H(") {
      has_h = true
      break
    }
  }
  if has_h && (tokens.length() == 5 || tokens.length() == 6) {
    match expand_hashed_cron(trimmed, seed_key) {
      Ok(e) => return Ok((JenkinsHashed, e))
      Err(err) => return Err(err)
    }
  }
  // Try standard 5/6/7-field Cron
  if tokens.length() == 5 || tokens.length() == 6 || tokens.length() == 7 {
    match parse(trimmed) {
      Ok(e) => {
        let fmt = match tokens.length() {
          5 => Standard5
          6 => Extended6
          _ => Quartz7
        }
        return Ok((fmt, e))
      }
      Err(_) => ()
    }
  }
  // Fallback to bilingual natural language
  match from_natural(trimmed) {
    Ok(e) => Ok((NaturalLanguage, e))
    Err(err) => Err(err)
  }
}
