///|
/// Severity level for a static Cron lint diagnostic.
#derive(Eq, Debug)
pub(all) enum LintSeverity {
  Info
  Warning
  Error
}

///|
pub impl Show for LintSeverity with fn output(self, logger) {
  match self {
    Info => logger.write_string("INFO")
    Warning => logger.write_string("WARN")
    Error => logger.write_string("ERROR")
  }
}

///|
/// A single static analysis finding produced by `CronExpr::lint`.
#derive(Eq, Debug)
pub(all) struct LintDiagnostic {
  code : String
  severity : LintSeverity
  message : String
  suggestion : String
}

///|
pub impl Show for LintDiagnostic with fn output(self, logger) {
  logger.write_string(
    "[\{self.severity} \{self.code}] \{self.message} (suggestion: \{self.suggestion})",
  )
}

///|
/// Checks if this expression can never fire (e.g. Feb 30 or Apr 31).
fn is_impossible_schedule(expr : CronExpr) -> Bool {
  let probe : DateTime = {
    year: 2024,
    month: 1,
    day: 1,
    hour: 0,
    minute: 0,
    second: 0,
  }
  expr.next(probe) is None
}

///|
/// Suggests a standard `@` macro if this expression is semantically equivalent to one.
pub fn CronExpr::suggest_macro(self : CronExpr) -> String? {
  if self.year is Some(_) {
    return None
  }
  let canonical = self.to_canonical_string()
  match canonical {
    "0 0 1 1 *" => Some("@yearly")
    "0 0 1 * *" => Some("@monthly")
    "0 0 * * 0" => Some("@weekly")
    "0 0 * * *" => Some("@daily")
    "0 * * * *" => Some("@hourly")
    "0 0 L * *" => Some("@end_of_month")
    "0 9-17 * * 1-5" => Some("@business_hours")
    _ => None
  }
}

///|
/// Runs static analysis rules on this `CronExpr` to detect common production pitfalls:
/// - `E001`: Impossible schedule (never triggers, e.g. Feb 30 or Apr 31)
/// - `W001`: Sub-minute high-frequency execution (> 1 run per minute)
/// - `W002`: Both day-of-month and day-of-week restricted (Vixie OR semantics pitfall)
/// - `W003`: Leap-day-only schedule (Feb 29 only fires every 4 years)
/// - `I001`: Expression can be simplified to a readable `@` macro
/// - `I002`: Non-canonical syntax (can be normalized via `to_canonical_string()`)
pub fn CronExpr::lint(self : CronExpr) -> Array[LintDiagnostic] {
  let diags : Array[LintDiagnostic] = []
  // E001: Impossible date
  if is_impossible_schedule(self) {
    diags.push({
      code: "E001",
      severity: Error,
      message: "schedule never fires (e.g. impossible calendar date like Feb 30 or Apr 31)",
      suggestion: "verify day-of-month and month fields or use 'L' for end of month",
    })
  }
  // W001: High-frequency sub-minute execution
  if self.has_seconds && self.second.values.length() > 1 {
    diags.push({
      code: "W001",
      severity: Warning,
      message: "sub-minute schedule triggers \{self.second.values.length()} times per active minute",
      suggestion: "ensure downstream systems can handle high-frequency bursts or add jitter",
    })
  }
  // W002: DOM + DOW both restricted
  if !self.day_of_month.is_wildcard && !self.day_of_week.is_wildcard {
    diags.push({
      code: "W002",
      severity: Warning,
      message: "both day-of-month and day-of-week are restricted; standard cron triggers when EITHER matches (OR semantics)",
      suggestion: "set one of day-of-month or day-of-week to '*' or '?' unless union behavior is intended",
    })
  }
  // W003: Leap-day-only schedule
  if self.month.values == [2] &&
    self.day_of_month.values == [29] &&
    self.day_of_month.specials.length() == 0 &&
    self.day_of_week.is_wildcard {
    diags.push({
      code: "W003",
      severity: Warning,
      message: "schedule only triggers on February 29 (leap years, once every 4 years)",
      suggestion: "use 'L' in day-of-month if you intended the last day of February every year",
    })
  }
  // I001: Macro simplification
  match self.suggest_macro() {
    Some(m) =>
      if to_ascii_upper(self.raw) != to_ascii_upper(m) {
        diags.push({
          code: "I001",
          severity: Info,
          message: "expression is equivalent to the readable macro '\{m}'",
          suggestion: "consider using '\{m}' for improved readability",
        })
      }
    None => ()
  }
  // I002: Non-canonical syntax
  let canonical = self.to_canonical_string()
  if !self.raw.has_prefix("@") && self.raw != canonical {
    diags.push({
      code: "I002",
      severity: Info,
      message: "expression can be normalized to canonical form '\{canonical}'",
      suggestion: "use '\{canonical}' for cleaner, standardized config",
    })
  }
  diags
}

///|
/// Returns true if `lint()` reports any `Warning` or `Error` diagnostics.
pub fn CronExpr::has_warnings(self : CronExpr) -> Bool {
  for d in self.lint() {
    if d.severity == Warning || d.severity == Error {
      return true
    }
  }
  false
}

///|
/// Computes a 0..100 health score for this Cron expression based on lint diagnostics.
pub fn CronExpr::health_score(self : CronExpr) -> Int32 {
  let mut score = 100
  for d in self.lint() {
    match d.severity {
      Error => score -= 60
      Warning => score -= 20
      Info => score -= 5
    }
  }
  if score < 0 {
    0
  } else {
    score
  }
}
