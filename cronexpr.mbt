///|
/// A parsed Cron expression supporting:
/// - Standard 5-field (`min hour dom month dow`)
/// - Extended 6-field (`sec min hour dom month dow`)
/// - Quartz 7-field (`sec min hour dom month dow year`)
/// - Standard and extended `@` macros.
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
  year : CronField?
}

///|
/// Expands standard and extended Cron `@` macros.
fn expand_macro(trimmed : String) -> String {
  match to_ascii_upper(trimmed) {
    "@YEARLY" | "@ANNUALLY" => "0 0 1 1 *"
    "@SEMIANNUALLY" => "0 0 1 1,7 *"
    "@QUARTERLY" => "0 0 1 1,4,7,10 *"
    "@MONTHLY" => "0 0 1 * *"
    "@WEEKLY" => "0 0 * * 0"
    "@DAILY" | "@MIDNIGHT" => "0 0 * * *"
    "@HOURLY" => "0 * * * *"
    "@EVERY_MINUTE" => "* * * * *"
    "@EVERY_SECOND" => "* * * * * *"
    "@WEEKDAYS" => "0 0 * * 1-5"
    "@WEEKENDS" => "0 0 * * 0,6"
    "@BUSINESS_HOURS" => "0 9-17 * * 1-5"
    "@END_OF_MONTH" => "0 0 L * *"
    _ => trimmed
  }
}

///|
/// Parses a 5-field, 6-field, or 7-field Quartz Cron expression (or a `@` macro).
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
  let (has_seconds, has_year) = match normalized.length() {
    5 => (false, false)
    6 => (true, false)
    7 => (true, true)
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
  let year : CronField? = if has_year {
    match parse_field("year", normalized[6], 1970, 2999, false, false, false) {
      Ok(f) => Some(f)
      Err(e) => return Err(e)
    }
  } else {
    None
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
    year,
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
/// Returns true if the expression has an explicit 7th year field.
pub fn CronExpr::has_year(self : CronExpr) -> Bool {
  self.year is Some(_)
}

///|
/// Returns the parsed `second` field.
pub fn CronExpr::second_field(self : CronExpr) -> CronField {
  self.second
}

///|
/// Returns the parsed `minute` field.
pub fn CronExpr::minute_field(self : CronExpr) -> CronField {
  self.minute
}

///|
/// Returns the parsed `hour` field.
pub fn CronExpr::hour_field(self : CronExpr) -> CronField {
  self.hour
}

///|
/// Returns the parsed `day_of_month` field.
pub fn CronExpr::day_of_month_field(self : CronExpr) -> CronField {
  self.day_of_month
}

///|
/// Returns the parsed `month` field.
pub fn CronExpr::month_field(self : CronExpr) -> CronField {
  self.month
}

///|
/// Returns the parsed `day_of_week` field.
pub fn CronExpr::day_of_week_field(self : CronExpr) -> CronField {
  self.day_of_week
}

///|
/// Returns the optional parsed `year` field (present in 7-field Quartz expressions).
pub fn CronExpr::year_field(self : CronExpr) -> CronField? {
  self.year
}

///|
fn CronExpr::year_matches(self : CronExpr, y : Int32) -> Bool {
  match self.year {
    None => true
    Some(yf) => yf.contains(y)
  }
}

///|
/// Returns true if the given date (year/month/day) satisfies the day-of-month
/// and day-of-week constraints.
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
  self.year_matches(dt.year) &&
  self.month.contains(dt.month) &&
  self.day_matches(dt) &&
  self.hour.contains(dt.hour) &&
  self.minute.contains(dt.minute) &&
  self.second.contains(dt.second)
}

///|
/// Computes the next trigger `DateTime` strictly after `after`.
/// Returns `None` if no valid trigger exists within the search horizon.
pub fn CronExpr::next(self : CronExpr, after : DateTime) -> DateTime? {
  let mut cur = match after.add_second() {
    Some(dt) => dt
    None => return None
  }
  let max_year = match self.year {
    Some(yf) => {
      let last_y = yf.last()
      if last_y < 2999 {
        last_y
      } else {
        2999
      }
    }
    None => if after.year + 100 < 2999 { after.year + 100 } else { 2999 }
  }
  while cur.year <= max_year {
    // 0. Match optional year field
    match self.year {
      Some(yf) =>
        if !yf.contains(cur.year) {
          match yf.next_ge(cur.year) {
            Some(ny) => {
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
              continue
            }
            None => return None
          }
        }
      None => ()
    }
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
    // 2. Match day (DOM / DOW) with O(1) bitset jump acceleration
    if !self.day_matches(cur) {
      let dim = days_in_month(cur.year, cur.month)
      if self.day_of_week.is_wildcard &&
        self.day_of_month.specials.length() == 0 {
        // O(1) jump directly to next allowed day-of-month or 1st of next month
        match self.day_of_month.next_ge(cur.day + 1) {
          Some(d) if d <= dim =>
            cur = {
              year: cur.year,
              month: cur.month,
              day: d,
              hour: 0,
              minute: 0,
              second: 0,
            }
          _ =>
            if cur.month < 12 {
              cur = {
                year: cur.year,
                month: cur.month + 1,
                day: 1,
                hour: 0,
                minute: 0,
                second: 0,
              }
            } else if cur.year < max_year {
              cur = {
                year: cur.year + 1,
                month: 1,
                day: 1,
                hour: 0,
                minute: 0,
                second: 0,
              }
            } else {
              return None
            }
        }
        continue
      }
      if self.day_of_month.is_wildcard &&
        self.day_of_week.specials.length() == 0 &&
        self.day_of_week.bitmask != 0UL {
        // O(1) 7-bit cyclic bitmask jump to next allowed weekday
        let dow = cur.day_of_week()
        let dup = self.day_of_week.bitmask | (self.day_of_week.bitmask << 7)
        let delta = (dup >> (dow + 1)).ctz() + 1
        if cur.day + delta <= dim {
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day + delta,
            hour: 0,
            minute: 0,
            second: 0,
          }
        } else if cur.month < 12 {
          cur = {
            year: cur.year,
            month: cur.month + 1,
            day: 1,
            hour: 0,
            minute: 0,
            second: 0,
          }
        } else if cur.year < max_year {
          cur = {
            year: cur.year + 1,
            month: 1,
            day: 1,
            hour: 0,
            minute: 0,
            second: 0,
          }
        } else {
          return None
        }
        continue
      }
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
  let min_year = match self.year {
    Some(yf) => {
      let first_y = yf.first()
      if first_y > 1970 {
        first_y
      } else {
        1970
      }
    }
    None => if before.year - 100 > 1970 { before.year - 100 } else { 1970 }
  }
  while cur.year >= min_year {
    // 0. Match optional year field
    match self.year {
      Some(yf) =>
        if !yf.contains(cur.year) {
          match yf.prev_le(cur.year) {
            Some(py) => {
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
              continue
            }
            None => return None
          }
        }
      None => ()
    }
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
    // 2. Match day (DOM / DOW) with O(1) bitset jump acceleration
    if !self.day_matches(cur) {
      if self.day_of_week.is_wildcard &&
        self.day_of_month.specials.length() == 0 {
        match self.day_of_month.prev_le(cur.day - 1) {
          Some(d) if d >= 1 =>
            cur = {
              year: cur.year,
              month: cur.month,
              day: d,
              hour: 23,
              minute: 59,
              second: 59,
            }
          _ =>
            if cur.month > 1 {
              let pm = cur.month - 1
              cur = {
                year: cur.year,
                month: pm,
                day: days_in_month(cur.year, pm),
                hour: 23,
                minute: 59,
                second: 59,
              }
            } else if cur.year > min_year {
              let py = cur.year - 1
              cur = {
                year: py,
                month: 12,
                day: 31,
                hour: 23,
                minute: 59,
                second: 59,
              }
            } else {
              return None
            }
        }
        continue
      }
      if self.day_of_month.is_wildcard &&
        self.day_of_week.specials.length() == 0 &&
        self.day_of_week.bitmask != 0UL {
        let dow = cur.day_of_week()
        let dup = self.day_of_week.bitmask | (self.day_of_week.bitmask << 7)
        let masked = dup & ((1UL << (dow + 7)) - 1UL)
        let highest = 63 - masked.clz()
        let delta = dow + 7 - highest
        if cur.day - delta >= 1 {
          cur = {
            year: cur.year,
            month: cur.month,
            day: cur.day - delta,
            hour: 23,
            minute: 59,
            second: 59,
          }
        } else if cur.month > 1 {
          let pm = cur.month - 1
          cur = {
            year: cur.year,
            month: pm,
            day: days_in_month(cur.year, pm),
            hour: 23,
            minute: 59,
            second: 59,
          }
        } else if cur.year > min_year {
          let py = cur.year - 1
          cur = {
            year: py,
            month: 12,
            day: 31,
            hour: 23,
            minute: 59,
            second: 59,
          }
        } else {
          return None
        }
        continue
      }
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
