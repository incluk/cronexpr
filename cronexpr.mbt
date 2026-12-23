///|
/// A parsed Cron expression supporting standard 5-field (`min hour dom month dow`)
/// and extended 6-field (`sec min hour dom month dow`) formats as well as `@` macros.
#derive(Eq, Debug)
pub struct CronExpr {
  raw : String
  has_seconds : Bool
  second : CronField
  minute : CronField
  hour : CronField
  day_of_month : CronField
  month : CronField
  day_of_week : CronField
}

///|
/// Expands standard Cron macros (`@yearly`, `@annually`, `@monthly`, `@weekly`, `@daily`, `@midnight`, `@hourly`).
fn expand_macro(trimmed : String) -> String {
  match to_ascii_upper(trimmed) {
    "@YEARLY" | "@ANNUALLY" => "0 0 1 1 *"
    "@MONTHLY" => "0 0 1 * *"
    "@WEEKLY" => "0 0 * * 0"
    "@DAILY" | "@MIDNIGHT" => "0 0 * * *"
    "@HOURLY" => "0 * * * *"
    _ => trimmed
  }
}

///|
/// Parses a 5-field or 6-field Cron expression (or a `@` macro).
pub fn parse(expr : String) -> Result[CronExpr, CronError] {
  let tokens = split_whitespace(expr)
  if tokens.length() == 0 {
    return Err(EmptyExpression)
  }
  let normalized = if tokens.length() == 1 {
    let expanded = expand_macro(tokens[0])
    split_whitespace(expanded)
  } else {
    tokens
  }
  let has_seconds = match normalized.length() {
    5 => false
    6 => true
    n => return Err(InvalidFieldCount(n))
  }
  let offset = if has_seconds { 1 } else { 0 }
  let second = if has_seconds {
    match parse_field("second", normalized[0], 0, 59, false, false, false) {
      Ok(f) => f
      Err(e) => return Err(e)
    }
  } else {
    make_fixed_field(0, 0, 59)
  }
  let minute = match
    parse_field("minute", normalized[offset], 0, 59, false, false, false) {
    Ok(f) => f
    Err(e) => return Err(e)
  }
  let hour = match
    parse_field("hour", normalized[offset + 1], 0, 23, false, false, false) {
    Ok(f) => f
    Err(e) => return Err(e)
  }
  let day_of_month = match
    parse_field(
      "day_of_month",
      normalized[offset + 2],
      1,
      31,
      false,
      false,
      true,
    ) {
    Ok(f) => f
    Err(e) => return Err(e)
  }
  let month = match
    parse_field("month", normalized[offset + 3], 1, 12, true, false, false) {
    Ok(f) => f
    Err(e) => return Err(e)
  }
  let day_of_week = match
    parse_field("day_of_week", normalized[offset + 4], 0, 6, false, true, false) {
    Ok(f) => f
    Err(e) => return Err(e)
  }
  Ok({
    raw: expr,
    has_seconds,
    second,
    minute,
    hour,
    day_of_month,
    month,
    day_of_week,
  })
}

///|
/// Returns true if `expr` is a syntactically valid Cron expression.
pub fn is_valid(expr : String) -> Bool {
  match parse(expr) {
    Ok(_) => true
    Err(_) => false
  }
}

///|
/// Returns the original expression string.
pub fn CronExpr::raw(self : CronExpr) -> String {
  self.raw
}

///|
/// Returns true if the expression was parsed with an explicit seconds field.
pub fn CronExpr::has_seconds(self : CronExpr) -> Bool {
  self.has_seconds
}

///|
/// Returns true if the given date (year/month/day) satisfies the day-of-month
/// and day-of-week constraints.
/// Follows standard Vixie cron semantics: when both day-of-month and day-of-week
/// are restricted (non-wildcard), a date matches if EITHER matches.
fn CronExpr::day_matches(self : CronExpr, dt : DateTime) -> Bool {
  let dom_match = self.day_of_month.matches_dom(dt.year, dt.month, dt.day)
  let dow_match = self.day_of_week.matches_dow(dt)
  if !self.day_of_month.is_wildcard && !self.day_of_week.is_wildcard {
    dom_match || dow_match
  } else {
    dom_match && dow_match
  }
}

///|
/// Returns true if `dt` matches this Cron expression.
pub fn CronExpr::matches(self : CronExpr, dt : DateTime) -> Bool {
  self.month.contains(dt.month) &&
  self.day_matches(dt) &&
  self.hour.contains(dt.hour) &&
  self.minute.contains(dt.minute) &&
  self.second.contains(dt.second)
}

///|
/// Computes the next trigger `DateTime` strictly after `after`.
/// Returns `None` if no valid trigger exists before the year 3000 (e.g. Feb 30).
pub fn CronExpr::next(self : CronExpr, after : DateTime) -> DateTime? {
  let mut cur = match after.add_second() {
    Some(dt) => dt
    None => return None
  }
  let max_year = if after.year + 100 < 2999 { after.year + 100 } else { 2999 }
  while cur.year <= max_year {
    // 1. Match month
    if !self.month.contains(cur.month) {
      match self.month.next_ge(cur.month) {
        Some(m) =>
          cur = {
            year: cur.year,
            month: m,
            day: 1,
            hour: 0,
            minute: 0,
            second: 0,
          }
        None => {
          let ny = cur.year + 1
          if ny > max_year {
            return None
          }
          cur = {
            year: ny,
            month: self.month.first(),
            day: 1,
            hour: 0,
            minute: 0,
            second: 0,
          }
        }
      }
      continue
    }
    // 2. Match day (DOM / DOW)
    if !self.day_matches(cur) {
      match cur.next_day_start() {
        Some(next_day) => cur = next_day
        None => return None
      }
      continue
    }
    // 3. Match hour
    if !self.hour.contains(cur.hour) {
      match self.hour.next_ge(cur.hour) {
        Some(h) =>
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day,
            hour: h,
            minute: 0,
            second: 0,
          }
        None =>
          match cur.next_day_start() {
            Some(next_day) => cur = next_day
            None => return None
          }
      }
      continue
    }
    // 4. Match minute
    if !self.minute.contains(cur.minute) {
      match self.minute.next_ge(cur.minute) {
        Some(min) =>
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day,
            hour: cur.hour,
            minute: min,
            second: 0,
          }
        None => {
          let next_h = cur.hour + 1
          if next_h < 24 {
            cur = {
              year: cur.year,
              month: cur.month,
              day: cur.day,
              hour: next_h,
              minute: 0,
              second: 0,
            }
          } else {
            match cur.next_day_start() {
              Some(next_day) => cur = next_day
              None => return None
            }
          }
        }
      }
      continue
    }
    // 5. Match second
    if !self.second.contains(cur.second) {
      match self.second.next_ge(cur.second) {
        Some(sec) =>
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day,
            hour: cur.hour,
            minute: cur.minute,
            second: sec,
          }
        None => {
          let next_min = cur.minute + 1
          if next_min < 60 {
            cur = {
              year: cur.year,
              month: cur.month,
              day: cur.day,
              hour: cur.hour,
              minute: next_min,
              second: 0,
            }
          } else if cur.hour + 1 < 24 {
            cur = {
              year: cur.year,
              month: cur.month,
              day: cur.day,
              hour: cur.hour + 1,
              minute: 0,
              second: 0,
            }
          } else {
            match cur.next_day_start() {
              Some(next_day) => cur = next_day
              None => return None
            }
          }
        }
      }
      continue
    }
    return Some(cur)
  }
  None
}

///|
/// Computes up to `count` upcoming trigger times strictly after `after`.
pub fn CronExpr::next_n(
  self : CronExpr,
  after : DateTime,
  count : Int32,
) -> Array[DateTime] {
  let result : Array[DateTime] = []
  if count <= 0 {
    return result
  }
  let mut cursor = after
  for i = 0; i < count; i = i + 1 {
    match self.next(cursor) {
      Some(dt) => {
        result.push(dt)
        cursor = dt
      }
      None => break
    }
  }
  result
}

///|
/// Computes the most recent trigger `DateTime` strictly before `before`.
/// Returns `None` if no valid trigger exists back to 1970.
pub fn CronExpr::prev(self : CronExpr, before : DateTime) -> DateTime? {
  let mut cur = match before.sub_second() {
    Some(dt) => dt
    None => return None
  }
  let min_year = if before.year - 100 > 1970 { before.year - 100 } else { 1970 }
  while cur.year >= min_year {
    // 1. Match month
    if !self.month.contains(cur.month) {
      match self.month.prev_le(cur.month) {
        Some(m) => {
          let dim = days_in_month(cur.year, m)
          cur = {
            year: cur.year,
            month: m,
            day: dim,
            hour: 23,
            minute: 59,
            second: 59,
          }
        }
        None => {
          let py = cur.year - 1
          if py < min_year {
            return None
          }
          let m = self.month.last()
          let dim = days_in_month(py, m)
          cur = {
            year: py,
            month: m,
            day: dim,
            hour: 23,
            minute: 59,
            second: 59,
          }
        }
      }
      continue
    }
    // 2. Match day
    if !self.day_matches(cur) {
      match cur.prev_day_end() {
        Some(prev_day) => cur = prev_day
        None => return None
      }
      continue
    }
    // 3. Match hour
    if !self.hour.contains(cur.hour) {
      match self.hour.prev_le(cur.hour) {
        Some(h) =>
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day,
            hour: h,
            minute: 59,
            second: 59,
          }
        None =>
          match cur.prev_day_end() {
            Some(prev_day) => cur = prev_day
            None => return None
          }
      }
      continue
    }
    // 4. Match minute
    if !self.minute.contains(cur.minute) {
      match self.minute.prev_le(cur.minute) {
        Some(min) =>
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day,
            hour: cur.hour,
            minute: min,
            second: 59,
          }
        None =>
          if cur.hour > 0 {
            cur = {
              year: cur.year,
              month: cur.month,
              day: cur.day,
              hour: cur.hour - 1,
              minute: 59,
              second: 59,
            }
          } else {
            match cur.prev_day_end() {
              Some(prev_day) => cur = prev_day
              None => return None
            }
          }
      }
      continue
    }
    // 5. Match second
    if !self.second.contains(cur.second) {
      match self.second.prev_le(cur.second) {
        Some(sec) =>
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day,
            hour: cur.hour,
            minute: cur.minute,
            second: sec,
          }
        None =>
          if cur.minute > 0 {
            cur = {
              year: cur.year,
              month: cur.month,
              day: cur.day,
              hour: cur.hour,
              minute: cur.minute - 1,
              second: 59,
            }
          } else if cur.hour > 0 {
            cur = {
              year: cur.year,
              month: cur.month,
              day: cur.day,
              hour: cur.hour - 1,
              minute: 59,
              second: 59,
            }
          } else {
            match cur.prev_day_end() {
              Some(prev_day) => cur = prev_day
              None => return None
            }
          }
      }
      continue
    }
    return Some(cur)
  }
  None
}

///|
/// Computes up to `count` previous trigger times strictly before `before` (most recent first).
pub fn CronExpr::prev_n(
  self : CronExpr,
  before : DateTime,
  count : Int32,
) -> Array[DateTime] {
  let result : Array[DateTime] = []
  if count <= 0 {
    return result
  }
  let mut cursor = before
  for i = 0; i < count; i = i + 1 {
    match self.prev(cursor) {
      Some(dt) => {
        result.push(dt)
        cursor = dt
      }
      None => break
    }
  }
  result
}
