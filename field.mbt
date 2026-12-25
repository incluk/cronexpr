///|
/// Special Quartz-style modifiers supported on day-of-month and day-of-week fields.
#derive(Eq, Debug)
pub(all) enum SpecialRule {
  /// `L` in day-of-month: last day of the month.
  LastDayOfMonth
  /// `L-n` in day-of-month: `n` days before the last day of the month.
  LastDayOffset(Int32)
  /// `LW` in day-of-month: last weekday (Mon-Fri) of the month.
  LastWeekdayOfMonth
  /// `nW` in day-of-month: nearest weekday (Mon-Fri) to day `n` within the same month.
  NearestWeekday(Int32)
  /// `dL` in day-of-week: last occurrence of weekday `d` (0=Sun..6=Sat) in the month.
  LastDowOfMonth(Int32)
  /// `d#n` in day-of-week: `n`-th (1..5) occurrence of weekday `d` in the month.
  NthDowOfMonth(Int32, Int32)
}

///|
/// Represents a single parsed Cron field with its allowed numeric values
/// and optional Quartz-style special rules (`L`, `W`, `#`).
#derive(Eq, Debug)
pub struct CronField {
  raw : String
  min : Int32
  max : Int32
  is_wildcard : Bool
  has_bitmask : Bool
  bitmask : UInt64
  values : Array[Int32]
  specials : Array[SpecialRule]
}

///|
/// Returns the 64-bit value bitmask when `max - min < 64` (all fields except 4-digit `year`),
/// where bit `(v - min)` is `1` iff numeric value `v` is allowed.
pub fn CronField::bitmask(self : CronField) -> UInt64? {
  if self.has_bitmask {
    Some(self.bitmask)
  } else {
    None
  }
}

///|
/// Returns the sorted list of allowed integer values for this field.
pub fn CronField::values(self : CronField) -> Array[Int32] {
  self.values.copy()
}

///|
/// Returns any Quartz-style special rules (`L`, `W`, `#`) present in this field.
pub fn CronField::specials(self : CronField) -> Array[SpecialRule] {
  self.specials.copy()
}

///|
/// Returns true if the field is an unrestricted wildcard (`*` or `?`).
pub fn CronField::is_wildcard(self : CronField) -> Bool {
  self.is_wildcard
}

///|
/// Returns the original raw text of this field.
pub fn CronField::raw(self : CronField) -> String {
  self.raw
}

///|
/// Returns true if `value` is in the static numeric values of this field.
/// Uses O(1) 64-bit bitmask lookup for standard fields and O(log N) binary search for 4-digit years.
pub fn CronField::contains(self : CronField, value : Int32) -> Bool {
  if value < self.min || value > self.max {
    return false
  }
  if self.has_bitmask {
    return ((self.bitmask >> (value - self.min)) & 1UL) != 0UL
  }
  let mut lo = 0
  let mut hi = self.values.length() - 1
  while lo <= hi {
    let mid = lo + (hi - lo) / 2
    let v = self.values[mid]
    if v == value {
      return true
    } else if v < value {
      lo = mid + 1
    } else {
      hi = mid - 1
    }
  }
  false
}

///|
/// Returns the smallest allowed value >= `value`, or None if none exists.
/// Uses O(1) hardware `ctz` bit-scan for standard fields and O(log N) binary search for years.
pub fn CronField::next_ge(self : CronField, value : Int32) -> Int32? {
  if value > self.max {
    return None
  }
  if self.has_bitmask {
    let offset = if value <= self.min { 0 } else { value - self.min }
    let shifted = self.bitmask >> offset
    if shifted == 0UL {
      return None
    }
    return Some(self.min + offset + shifted.ctz())
  }
  let mut lo = 0
  let mut hi = self.values.length() - 1
  let mut ans : Int32? = None
  while lo <= hi {
    let mid = lo + (hi - lo) / 2
    let v = self.values[mid]
    if v >= value {
      ans = Some(v)
      hi = mid - 1
    } else {
      lo = mid + 1
    }
  }
  ans
}

///|
/// Returns the largest allowed value <= `value`, or None if none exists.
/// Uses O(1) hardware `clz` bit-scan for standard fields and O(log N) binary search for years.
pub fn CronField::prev_le(self : CronField, value : Int32) -> Int32? {
  if value < self.min {
    return None
  }
  if self.has_bitmask {
    let offset = if value >= self.max {
      self.max - self.min
    } else {
      value - self.min
    }
    let masked = if offset >= 63 {
      self.bitmask
    } else {
      self.bitmask & ((1UL << (offset + 1)) - 1UL)
    }
    if masked == 0UL {
      return None
    }
    return Some(self.min + (63 - masked.clz()))
  }
  let mut lo = 0
  let mut hi = self.values.length() - 1
  let mut ans : Int32? = None
  while lo <= hi {
    let mid = lo + (hi - lo) / 2
    let v = self.values[mid]
    if v <= value {
      ans = Some(v)
      lo = mid + 1
    } else {
      hi = mid - 1
    }
  }
  ans
}

///|
/// Returns the smallest allowed value in this field.
fn CronField::first(self : CronField) -> Int32 {
  self.values[0]
}

///|
/// Returns the largest allowed value in this field.
fn CronField::last(self : CronField) -> Int32 {
  self.values[self.values.length() - 1]
}

///|
fn to_ascii_upper(s : String) -> String {
  let sb = StringBuilder()
  for ch in s {
    if ch >= 'a' && ch <= 'z' {
      let code = ch.to_int() - 32
      match code.to_char() {
        Some(c) => sb.write_char(c)
        None => sb.write_char(ch)
      }
    } else {
      sb.write_char(ch)
    }
  }
  sb.to_string()
}

///|
fn split_by_char(s : String, sep : Char) -> Array[String] {
  let parts : Array[String] = []
  let sb = StringBuilder()
  for ch in s {
    if ch == sep {
      parts.push(sb.to_string())
      sb.reset()
    } else {
      sb.write_char(ch)
    }
  }
  parts.push(sb.to_string())
  parts
}

///|
fn split_whitespace(s : String) -> Array[String] {
  let parts : Array[String] = []
  let sb = StringBuilder()
  let mut in_token = false
  for ch in s {
    if ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n' {
      if in_token {
        parts.push(sb.to_string())
        sb.reset()
        in_token = false
      }
    } else {
      sb.write_char(ch)
      in_token = true
    }
  }
  if in_token {
    parts.push(sb.to_string())
  }
  parts
}

///|
fn parse_nonneg_int(s : String) -> Int32? {
  if s.length() == 0 {
    return None
  }
  let mut acc = 0
  for ch in s {
    if ch < '0' || ch > '9' {
      return None
    }
    acc = acc * 10 + (ch.to_int() - '0'.to_int())
    if acc > 1000000 {
      return None
    }
  }
  Some(acc)
}

///|
fn strip_suffix_char(s : String, suffix : Char) -> String? {
  let chars = s.to_array()
  if chars.length() == 0 || chars[chars.length() - 1] != suffix {
    return None
  }
  let sb = StringBuilder()
  for i = 0; i < chars.length() - 1; i = i + 1 {
    sb.write_char(chars[i])
  }
  Some(sb.to_string())
}

///|
fn strip_prefix_str(s : String, prefix : String) -> String? {
  let sc = s.to_array()
  let pc = prefix.to_array()
  if sc.length() < pc.length() {
    return None
  }
  for i = 0; i < pc.length(); i = i + 1 {
    if sc[i] != pc[i] {
      return None
    }
  }
  let sb = StringBuilder()
  for i = pc.length(); i < sc.length(); i = i + 1 {
    sb.write_char(sc[i])
  }
  Some(sb.to_string())
}

///|
fn parse_month_alias(token : String) -> Int32? {
  match to_ascii_upper(token) {
    "JAN" => Some(1)
    "FEB" => Some(2)
    "MAR" => Some(3)
    "APR" => Some(4)
    "MAY" => Some(5)
    "JUN" => Some(6)
    "JUL" => Some(7)
    "AUG" => Some(8)
    "SEP" => Some(9)
    "OCT" => Some(10)
    "NOV" => Some(11)
    "DEC" => Some(12)
    _ => None
  }
}

///|
fn parse_dow_alias(token : String) -> Int32? {
  match to_ascii_upper(token) {
    "SUN" => Some(0)
    "MON" => Some(1)
    "TUE" => Some(2)
    "WED" => Some(3)
    "THU" => Some(4)
    "FRI" => Some(5)
    "SAT" => Some(6)
    _ => None
  }
}

///|
fn parse_atom(
  field_name : String,
  token : String,
  min : Int32,
  max : Int32,
  allow_month_alias : Bool,
  allow_dow_alias : Bool,
) -> Result[Int32, CronError] {
  if allow_month_alias {
    match parse_month_alias(token) {
      Some(v) => return Ok(v)
      None => ()
    }
  }
  if allow_dow_alias {
    match parse_dow_alias(token) {
      Some(v) => return Ok(v)
      None => ()
    }
  }
  match parse_nonneg_int(token) {
    None => Err(InvalidFieldValue(field_name, token))
    Some(raw_val) => {
      // In day-of-week, 7 is a standard alias for Sunday (0)
      let val = if allow_dow_alias && raw_val == 7 { 0 } else { raw_val }
      if val < min || val > max {
        Err(OutOfRange(field_name, raw_val, min, max))
      } else {
        Ok(val)
      }
    }
  }
}

///|
/// Attempts to parse Quartz-style special day-of-month tokens: `L`, `LW`, `L-n`, `nW`.
fn try_parse_dom_special(
  field_name : String,
  item : String,
) -> Result[SpecialRule?, CronError] {
  let upper = to_ascii_upper(item)
  if upper == "L" {
    return Ok(Some(LastDayOfMonth))
  }
  if upper == "LW" {
    return Ok(Some(LastWeekdayOfMonth))
  }
  match strip_prefix_str(upper, "L-") {
    Some(rest) =>
      match parse_nonneg_int(rest) {
        None => return Err(InvalidFieldValue(field_name, item))
        Some(offset) =>
          if offset < 1 || offset > 30 {
            return Err(OutOfRange(field_name, offset, 1, 30))
          } else {
            return Ok(Some(LastDayOffset(offset)))
          }
      }
    None => ()
  }
  match strip_suffix_char(upper, 'W') {
    Some(rest) =>
      match parse_nonneg_int(rest) {
        None => return Err(InvalidFieldValue(field_name, item))
        Some(day) =>
          if day < 1 || day > 31 {
            return Err(OutOfRange(field_name, day, 1, 31))
          } else {
            return Ok(Some(NearestWeekday(day)))
          }
      }
    None => ()
  }
  Ok(None)
}

///|
/// Attempts to parse Quartz-style special day-of-week tokens: `dL` (e.g. `5L`, `FRIL`)
/// and `d#n` (e.g. `1#2`, `MON#2`).
fn try_parse_dow_special(
  field_name : String,
  item : String,
) -> Result[SpecialRule?, CronError] {
  let upper = to_ascii_upper(item)
  let hash_parts = split_by_char(upper, '#')
  if hash_parts.length() > 2 {
    return Err(InvalidFieldValue(field_name, item))
  }
  if hash_parts.length() == 2 {
    let dow = match parse_atom(field_name, hash_parts[0], 0, 6, false, true) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    let nth = match parse_nonneg_int(hash_parts[1]) {
      None => return Err(InvalidFieldValue(field_name, item))
      Some(n) =>
        if n < 1 || n > 5 {
          return Err(OutOfRange(field_name, n, 1, 5))
        } else {
          n
        }
    }
    return Ok(Some(NthDowOfMonth(dow, nth)))
  }
  if upper != "L" {
    match strip_suffix_char(upper, 'L') {
      Some(rest) => {
        let dow = match parse_atom(field_name, rest, 0, 6, false, true) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        return Ok(Some(LastDowOfMonth(dow)))
      }
      None => ()
    }
  }
  Ok(None)
}

///|
fn parse_field(
  field_name : String,
  raw : String,
  min : Int32,
  max : Int32,
  allow_month_alias : Bool,
  allow_dow_alias : Bool,
  allow_dom_special : Bool,
) -> Result[CronField, CronError] {
  if raw.length() == 0 {
    return Err(InvalidFieldValue(field_name, raw))
  }
  let size = max - min + 1
  let flags = Array::make(size, false)
  let specials : Array[SpecialRule] = []
  let items = split_by_char(raw, ',')
  for item in items {
    if item.length() == 0 {
      return Err(InvalidFieldValue(field_name, raw))
    }
    // Check Quartz special modifiers on day-of-month
    if allow_dom_special {
      match try_parse_dom_special(field_name, item) {
        Ok(Some(rule)) => {
          specials.push(rule)
          continue
        }
        Ok(None) => ()
        Err(e) => return Err(e)
      }
    }
    // Check Quartz special modifiers on day-of-week
    if allow_dow_alias {
      match try_parse_dow_special(field_name, item) {
        Ok(Some(rule)) => {
          specials.push(rule)
          continue
        }
        Ok(None) => ()
        Err(e) => return Err(e)
      }
    }
    let slash_parts = split_by_char(item, '/')
    if slash_parts.length() > 2 {
      return Err(InvalidFieldValue(field_name, item))
    }
    let base_part = slash_parts[0]
    let step = if slash_parts.length() == 2 {
      match parse_nonneg_int(slash_parts[1]) {
        None => return Err(InvalidFieldValue(field_name, item))
        Some(s) =>
          if s <= 0 {
            return Err(InvalidStep(field_name, s))
          } else {
            s
          }
      }
    } else {
      1
    }
    let (range_start, range_end) = if base_part == "*" || base_part == "?" {
      (min, max)
    } else {
      let dash_parts = split_by_char(base_part, '-')
      if dash_parts.length() > 2 {
        return Err(InvalidFieldValue(field_name, item))
      } else if dash_parts.length() == 2 {
        let s_val = match
          parse_atom(
            field_name,
            dash_parts[0],
            min,
            max,
            allow_month_alias,
            allow_dow_alias,
          ) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        let e_raw = dash_parts[1]
        let e_val = if allow_dow_alias && e_raw == "7" {
          7
        } else {
          match
            parse_atom(
              field_name, e_raw, min, max, allow_month_alias, allow_dow_alias,
            ) {
            Ok(v) => v
            Err(e) => return Err(e)
          }
        }
        if s_val > e_val {
          return Err(InvalidRange(field_name, s_val, e_val))
        }
        (s_val, e_val)
      } else {
        let single = match
          parse_atom(
            field_name, base_part, min, max, allow_month_alias, allow_dow_alias,
          ) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        if slash_parts.length() == 2 {
          (single, max)
        } else {
          (single, single)
        }
      }
    }
    let mut v = range_start
    while v <= range_end {
      let norm = if allow_dow_alias && v == 7 { 0 } else { v }
      flags[norm - min] = true
      v += step
    }
  }
  let values : Array[Int32] = []
  let has_bitmask = size <= 64
  let mut bitmask : UInt64 = 0UL
  for i = 0; i < size; i = i + 1 {
    if flags[i] {
      values.push(min + i)
      if has_bitmask {
        bitmask = bitmask | (1UL << i)
      }
    }
  }
  let is_wildcard = raw == "*" || raw == "?"
  Ok({ raw, min, max, is_wildcard, has_bitmask, bitmask, values, specials, })
}

///|
fn make_fixed_field(value : Int32, min : Int32, max : Int32) -> CronField {
  let has_bitmask = max - min + 1 <= 64
  let bitmask = if has_bitmask { 1UL << (value - min) } else { 0UL }
  {
    raw: "\{value}",
    min,
    max,
    is_wildcard: false,
    has_bitmask,
    bitmask,
    values: [value],
    specials: [],
  }
}

///|
/// Computes the nearest weekday (Mon-Fri) to `target_day` within `(year, month)`.
fn nearest_weekday_in_month(
  year : Int32,
  month : Int32,
  target_day : Int32,
) -> Int32 {
  let dim = days_in_month(year, month)
  let clamped = if target_day > dim { dim } else { target_day }
  let dt : DateTime = {
    year,
    month,
    day: clamped,
    hour: 0,
    minute: 0,
    second: 0,
  }
  let dow = dt.day_of_week()
  if dow == 6 {
    // Saturday: move to Friday unless it's the 1st (then move to Monday 3rd)
    if clamped == 1 {
      3
    } else {
      clamped - 1
    }
  } else if dow == 0 {
    // Sunday: move to Monday unless it's the last day of the month (then move to Friday)
    if clamped == dim {
      clamped - 2
    } else {
      clamped + 1
    }
  } else {
    clamped
  }
}

///|
/// Computes the last weekday (Mon-Fri) of `(year, month)`.
fn last_weekday_in_month(year : Int32, month : Int32) -> Int32 {
  let dim = days_in_month(year, month)
  let dt : DateTime = { year, month, day: dim, hour: 0, minute: 0, second: 0, }
  let dow = dt.day_of_week()
  if dow == 6 {
    dim - 1
  } else if dow == 0 {
    dim - 2
  } else {
    dim
  }
}

///|
/// Evaluates whether a day-of-month field matches `(year, month, day)`.
fn CronField::matches_dom(
  self : CronField,
  year : Int32,
  month : Int32,
  day : Int32,
) -> Bool {
  if self.contains(day) {
    return true
  }
  let dim = days_in_month(year, month)
  for rule in self.specials {
    match rule {
      LastDayOfMonth => if day == dim { return true }
      LastDayOffset(offset) => {
        let target = dim - offset
        if target >= 1 && day == target {
          return true
        }
      }
      LastWeekdayOfMonth =>
        if day == last_weekday_in_month(year, month) {
          return true
        }
      NearestWeekday(target) =>
        if target <= dim && day == nearest_weekday_in_month(year, month, target) {
          return true
        }
      _ => ()
    }
  }
  false
}

///|
/// Evaluates whether a day-of-week field matches `dt`.
fn CronField::matches_dow(self : CronField, dt : DateTime) -> Bool {
  let dow = dt.day_of_week()
  if self.contains(dow) {
    return true
  }
  let dim = days_in_month(dt.year, dt.month)
  for rule in self.specials {
    match rule {
      LastDowOfMonth(target_dow) =>
        // Last occurrence of target_dow in month means adding 7 exceeds dim
        if dow == target_dow && dt.day + 7 > dim {
          return true
        }
      NthDowOfMonth(target_dow, nth) => {
        let occurrence = (dt.day - 1) / 7 + 1
        if dow == target_dow && occurrence == nth {
          return true
        }
      }
      _ => ()
    }
  }
  false
}
