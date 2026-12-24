///|
/// Target Cron ecosystem dialects supported for compatibility checking and conversion.
#derive(Eq, Debug)
pub(all) enum CronDialect {
  /// Standard 5-field POSIX/Vixie Cron (`min hour dom month dow`, no `L`/`W`/`#`).
  Posix5
  /// GitHub Actions `schedule.cron` (strict 5-field POSIX, no macros or Quartz modifiers).
  GitHubActions
  /// Spring Framework 6-field Cron (`sec min hour dom month dow`, supports `L`/`W`/`#`).
  Spring6
  /// Quartz 6-field Cron (`sec min hour dom month dow`, requires `?` in DOM or DOW).
  Quartz6
  /// Quartz 7-field Cron (`sec min hour dom month dow year`, requires `?` in DOM or DOW).
  Quartz7
  /// AWS EventBridge `cron(min hour dom month dow year)` (1=SUN..7=SAT, requires `?`).
  AwsEventBridge
}

///|
/// Checks whether this `CronExpr` is compatible with `dialect` and returns
/// a list of incompatibility reasons (empty array means fully compatible).
pub fn CronExpr::check_dialect(
  self : CronExpr,
  dialect : CronDialect,
) -> Array[String] {
  let issues : Array[String] = []
  let has_specials = self.day_of_month.specials.length() > 0 ||
    self.day_of_week.specials.length() > 0
  let has_subminute = self.second.values != [0] ||
    self.second.specials.length() > 0
  match dialect {
    Posix5 | GitHubActions => {
      if has_subminute {
        issues.push(
          "seconds field other than 0 is not supported in 5-field POSIX/GitHub Actions",
        )
      }
      if self.year is Some(_) {
        issues.push(
          "year field is not supported in 5-field POSIX/GitHub Actions",
        )
      }
      if has_specials {
        issues.push(
          "Quartz modifiers (L/W/#) are not supported in POSIX/GitHub Actions",
        )
      }
    }
    Spring6 =>
      if self.year is Some(_) {
        issues.push("year field is not supported in Spring 6-field Cron")
      }
    Quartz6 => {
      if self.year is Some(_) {
        issues.push(
          "year field is not supported in Quartz 6-field mode (use Quartz7)",
        )
      }
      if !self.day_of_month.is_wildcard && !self.day_of_week.is_wildcard {
        issues.push(
          "Quartz requires either day-of-month or day-of-week to be '?'",
        )
      }
    }
    Quartz7 =>
      if !self.day_of_month.is_wildcard && !self.day_of_week.is_wildcard {
        issues.push(
          "Quartz requires either day-of-month or day-of-week to be '?'",
        )
      }
    AwsEventBridge => {
      if has_subminute {
        issues.push(
          "AWS EventBridge does not support sub-minute (seconds) scheduling",
        )
      }
      if !self.day_of_month.is_wildcard && !self.day_of_week.is_wildcard {
        issues.push(
          "AWS EventBridge requires either day-of-month or day-of-week to be '?'",
        )
      }
    }
  }
  issues
}

///|
/// Formats a day-of-week field shifted to 1=SUN..7=SAT for AWS EventBridge.
fn format_aws_dow(field : CronField) -> String {
  if field.is_wildcard {
    return "?"
  }
  let shifted = field.values.map(fn(d) { d + 1 })
  let parts = compress_int_ranges(shifted)
  for rule in field.specials {
    match rule {
      LastDowOfMonth(d) => parts.push("\{d + 1}L")
      NthDowOfMonth(d, n) => parts.push("\{d + 1}#\{n}")
      _ => ()
    }
  }
  join_strings(parts, ",")
}

///|
/// Converts this `CronExpr` into the target `CronDialect` string format.
/// Returns `Err(InvalidFieldValue)` if the expression uses features unsupported by `dialect`.
pub fn CronExpr::to_dialect(
  self : CronExpr,
  dialect : CronDialect,
) -> Result[String, CronError] {
  let issues = self.check_dialect(dialect)
  if issues.length() > 0 {
    return Err(InvalidFieldValue("dialect", join_strings(issues, "; ")))
  }
  let sec_s = self.second.to_canonical_string()
  let min_s = self.minute.to_canonical_string()
  let hr_s = self.hour.to_canonical_string()
  let dom_s = self.day_of_month.to_canonical_string()
  let mon_s = self.month.to_canonical_string()
  let dow_s = self.day_of_week.to_canonical_string()
  let yr_s = match self.year {
    Some(y) => y.to_canonical_string()
    None => "*"
  }
  match dialect {
    Posix5 | GitHubActions => Ok("\{min_s} \{hr_s} \{dom_s} \{mon_s} \{dow_s}")
    Spring6 => Ok("\{sec_s} \{min_s} \{hr_s} \{dom_s} \{mon_s} \{dow_s}")
    Quartz6 => {
      let (q_dom, q_dow) = if !self.day_of_week.is_wildcard {
        ("?", dow_s)
      } else {
        (dom_s, "?")
      }
      Ok("\{sec_s} \{min_s} \{hr_s} \{q_dom} \{mon_s} \{q_dow}")
    }
    Quartz7 => {
      let (q_dom, q_dow) = if !self.day_of_week.is_wildcard {
        ("?", dow_s)
      } else {
        (dom_s, "?")
      }
      Ok("\{sec_s} \{min_s} \{hr_s} \{q_dom} \{mon_s} \{q_dow} \{yr_s}")
    }
    AwsEventBridge => {
      let (a_dom, a_dow) = if !self.day_of_week.is_wildcard {
        ("?", format_aws_dow(self.day_of_week))
      } else {
        (dom_s, "?")
      }
      Ok("cron(\{min_s} \{hr_s} \{a_dom} \{mon_s} \{a_dow} \{yr_s})")
    }
  }
}
