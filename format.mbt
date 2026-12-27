///|
fn format_special_rule(rule : SpecialRule) -> String {
  match rule {
    LastDayOfMonth => "L"
    LastDayOffset(n) => "L-\{n}"
    LastWeekdayOfMonth => "LW"
    NearestWeekday(d) => "\{d}W"
    LastDowOfMonth(d) => "\{d}L"
    NthDowOfMonth(d, n) => "\{d}#\{n}"
  }
}

///|
/// Compresses a sorted array of integers into compact Cron ranges (e.g. `[1,2,3,4,5]` -> `1-5`).
fn compress_int_ranges(values : Array[Int32]) -> Array[String] {
  let parts : Array[String] = []
  let n = values.length()
  let mut i = 0
  while i < n {
    let start = values[i]
    let mut end = start
    while i + 1 < n && values[i + 1] == end + 1 {
      i += 1
      end = values[i]
    }
    if end - start >= 2 {
      parts.push("\{start}-\{end}")
    } else if end == start + 1 {
      parts.push("\{start}")
      parts.push("\{end}")
    } else {
      parts.push("\{start}")
    }
    i += 1
  }
  parts
}

///|
/// Formats this `CronField` into its canonical, normalized Cron token string.
pub fn CronField::to_canonical_string(self : CronField) -> String {
  if self.is_wildcard {
    return "*"
  }
  let full_len = self.max - self.min + 1
  if self.specials.length() == 0 && self.values.length() == full_len {
    return "*"
  }
  if self.specials.length() == 0 {
    match detect_uniform_step(self.values, self.min, self.max) {
      Some(step) => return "*/\{step}"
      None => ()
    }
  }
  let parts = compress_int_ranges(self.values)
  for rule in self.specials {
    parts.push(format_special_rule(rule))
  }
  join_strings(parts, ",")
}

///|
/// Formats this `CronExpr` into its canonical normalized string representation
/// (5-field if no seconds/year, 6-field if seconds, 7-field if year is specified).
pub fn CronExpr::to_canonical_string(self : CronExpr) -> String {
  let min_s = self.minute.to_canonical_string()
  let hr_s = self.hour.to_canonical_string()
  let dom_s = self.day_of_month.to_canonical_string()
  let mon_s = self.month.to_canonical_string()
  let dow_s = self.day_of_week.to_canonical_string()
  match self.year {
    Some(yf) => {
      let sec_s = self.second.to_canonical_string()
      let yr_s = yf.to_canonical_string()
      "\{sec_s} \{min_s} \{hr_s} \{dom_s} \{mon_s} \{dow_s} \{yr_s}"
    }
    None =>
      if self.has_seconds {
        let sec_s = self.second.to_canonical_string()
        "\{sec_s} \{min_s} \{hr_s} \{dom_s} \{mon_s} \{dow_s}"
      } else {
        "\{min_s} \{hr_s} \{dom_s} \{mon_s} \{dow_s}"
      }
  }
}

///|
/// Converts this `CronExpr` to a canonical 6-field string (`sec min hour dom month dow`).
pub fn CronExpr::to_six_field_string(self : CronExpr) -> String {
  let sec_s = self.second.to_canonical_string()
  let min_s = self.minute.to_canonical_string()
  let hr_s = self.hour.to_canonical_string()
  let dom_s = self.day_of_month.to_canonical_string()
  let mon_s = self.month.to_canonical_string()
  let dow_s = self.day_of_week.to_canonical_string()
  "\{sec_s} \{min_s} \{hr_s} \{dom_s} \{mon_s} \{dow_s}"
}

///|
/// Converts this `CronExpr` to a 5-field string if its seconds field is fixed to `0`
/// and no year restriction is set; otherwise returns `None`.
pub fn CronExpr::to_five_field_string(self : CronExpr) -> String? {
  if self.year is Some(_) {
    return None
  }
  if self.second.values != [0] || self.second.specials.length() > 0 {
    return None
  }
  let min_s = self.minute.to_canonical_string()
  let hr_s = self.hour.to_canonical_string()
  let dom_s = self.day_of_month.to_canonical_string()
  let mon_s = self.month.to_canonical_string()
  let dow_s = self.day_of_week.to_canonical_string()
  Some("\{min_s} \{hr_s} \{dom_s} \{mon_s} \{dow_s}")
}

///|
fn field_values_equal(a : CronField, b : CronField) -> Bool {
  a.values == b.values && a.specials == b.specials
}

///|
fn field_semantically_equal(a : CronField, b : CronField) -> Bool {
  a.values == b.values &&
  a.specials == b.specials &&
  a.is_wildcard == b.is_wildcard
}

///|
/// Returns true if two `CronExpr` values are semantically identical
/// regardless of formatting, aliases, redundant ranges (`0-59/1` == `*`), or macro notation
/// (e.g. `@daily` == `0 0 * * *` == `0 0 0 * * *`).
/// Preserves `is_wildcard` distinction on `day_of_month` and `day_of_week` where Vixie OR semantics apply.
pub fn CronExpr::equivalent(self : CronExpr, other : CronExpr) -> Bool {
  let full_years = 2999 - 1970 + 1
  let year_eq = match (self.year, other.year) {
    (None, None) => true
    (Some(ya), Some(yb)) => field_values_equal(ya, yb)
    (Some(ya), None) => ya.is_wildcard || ya.values.length() == full_years
    (None, Some(yb)) => yb.is_wildcard || yb.values.length() == full_years
  }
  field_values_equal(self.second, other.second) &&
  field_values_equal(self.minute, other.minute) &&
  field_values_equal(self.hour, other.hour) &&
  field_semantically_equal(self.day_of_month, other.day_of_month) &&
  field_values_equal(self.month, other.month) &&
  field_semantically_equal(self.day_of_week, other.day_of_week) &&
  year_eq
}
