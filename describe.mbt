///|
fn dow_name_zh(d : Int32) -> String {
  match d {
    0 => "周日"
    1 => "周一"
    2 => "周二"
    3 => "周三"
    4 => "周四"
    5 => "周五"
    6 => "周六"
    _ => "\{d}"
  }
}

///|
fn dow_name_en(d : Int32) -> String {
  match d {
    0 => "Sunday"
    1 => "Monday"
    2 => "Tuesday"
    3 => "Wednesday"
    4 => "Thursday"
    5 => "Friday"
    6 => "Saturday"
    _ => "\{d}"
  }
}

///|
fn ordinal_en(n : Int32) -> String {
  match n {
    1 => "1st"
    2 => "2nd"
    3 => "3rd"
    _ => "\{n}th"
  }
}

///|
fn month_name_en(m : Int32) -> String {
  match m {
    1 => "January"
    2 => "February"
    3 => "March"
    4 => "April"
    5 => "May"
    6 => "June"
    7 => "July"
    8 => "August"
    9 => "September"
    10 => "October"
    11 => "November"
    12 => "December"
    _ => "\{m}"
  }
}

///|
fn join_strings(items : Array[String], sep : String) -> String {
  let sb = StringBuilder()
  for i = 0; i < items.length(); i = i + 1 {
    if i > 0 {
      sb.write_string(sep)
    }
    sb.write_string(items[i])
  }
  sb.to_string()
}

///|
fn detect_uniform_step(
  values : Array[Int32],
  min : Int32,
  max : Int32,
) -> Int32? {
  if values.length() < 2 || values[0] != min {
    return None
  }
  let step = values[1] - values[0]
  if step <= 1 {
    return None
  }
  let mut expected = min
  let mut idx = 0
  while expected <= max {
    if idx >= values.length() || values[idx] != expected {
      return None
    }
    expected += step
    idx += 1
  }
  if idx == values.length() {
    Some(step)
  } else {
    None
  }
}

///|
fn is_contiguous(values : Array[Int32]) -> Bool {
  if values.length() < 2 {
    return false
  }
  for i = 1; i < values.length(); i = i + 1 {
    if values[i] != values[i - 1] + 1 {
      return false
    }
  }
  true
}

///|
fn describe_special_zh(rule : SpecialRule) -> String {
  match rule {
    LastDayOfMonth => "每月最后一天"
    LastDayOffset(n) => "每月倒数第 \{n + 1} 天"
    LastWeekdayOfMonth => "每月最后一个工作日"
    NearestWeekday(d) => "每月最接近 \{d} 日的工作日"
    LastDowOfMonth(dow) => "每月最后一个\{dow_name_zh(dow)}"
    NthDowOfMonth(dow, nth) => "每月第 \{nth} 个\{dow_name_zh(dow)}"
  }
}

///|
fn describe_special_en(rule : SpecialRule) -> String {
  match rule {
    LastDayOfMonth => "on the last day of the month"
    LastDayOffset(n) => "\{n} days before the end of the month"
    LastWeekdayOfMonth => "on the last weekday of the month"
    NearestWeekday(d) => "on the nearest weekday to day \{d} of the month"
    LastDowOfMonth(dow) => "on the last \{dow_name_en(dow)} of the month"
    NthDowOfMonth(dow, nth) =>
      "on the \{ordinal_en(nth)} \{dow_name_en(dow)} of the month"
  }
}

///|
/// Produces a human-readable Chinese description of this Cron expression,
/// including Quartz-style `L`, `W`, and `#` modifiers.
pub fn CronExpr::describe_zh(self : CronExpr) -> String {
  let parts : Array[String] = []
  // Optional year
  match self.year {
    Some(yf) =>
      if !yf.is_wildcard {
        parts.push("\{yf.to_canonical_string()} 年")
      }
    None => ()
  }
  // Month
  if !self.month.is_wildcard {
    let vals = self.month.values
    if is_contiguous(vals) && vals.length() >= 3 {
      parts.push("每年 \{vals[0]} 月至 \{vals[vals.length() - 1]} 月")
    } else {
      let names = vals.map(fn(m) { "\{m}月" })
      parts.push("每年 " + join_strings(names, "、"))
    }
  }
  // Day of month
  if !self.day_of_month.is_wildcard {
    let dom_items : Array[String] = []
    if self.day_of_month.values.length() > 0 {
      let names = self.day_of_month.values.map(fn(d) { "\{d}日" })
      dom_items.push("每月 " + join_strings(names, "、"))
    }
    for rule in self.day_of_month.specials {
      dom_items.push(describe_special_zh(rule))
    }
    parts.push(join_strings(dom_items, "、"))
  }
  // Day of week
  if !self.day_of_week.is_wildcard {
    let dow_items : Array[String] = []
    let vals = self.day_of_week.values
    if vals.length() > 0 {
      if is_contiguous(vals) && vals.length() >= 3 {
        dow_items.push(
          "每\{dow_name_zh(vals[0])}至\{dow_name_zh(vals[vals.length() - 1])}",
        )
      } else {
        let names = vals.map(dow_name_zh)
        dow_items.push("每" + join_strings(names, "、"))
      }
    }
    for rule in self.day_of_week.specials {
      dow_items.push(describe_special_zh(rule))
    }
    parts.push(join_strings(dow_items, "、"))
  }
  if self.month.is_wildcard &&
    self.day_of_month.is_wildcard &&
    self.day_of_week.is_wildcard {
    if !self.hour.is_wildcard {
      parts.push("每天")
    }
  }
  // Time of day
  if !self.hour.is_wildcard &&
    self.hour.values.length() == 1 &&
    !self.minute.is_wildcard &&
    self.minute.values.length() == 1 &&
    (!self.has_seconds || self.second.values.length() == 1) {
    let h = pad2(self.hour.values[0])
    let m = pad2(self.minute.values[0])
    if self.has_seconds {
      let s = pad2(self.second.values[0])
      parts.push("\{h}:\{m}:\{s}")
    } else {
      parts.push("\{h}:\{m}")
    }
  } else {
    if !self.hour.is_wildcard {
      match detect_uniform_step(self.hour.values, 0, 23) {
        Some(step) => parts.push("每隔 \{step} 小时")
        None => {
          let names = self.hour.values.map(fn(h) { "\{pad2(h)}时" })
          parts.push(join_strings(names, "、"))
        }
      }
    }
    if self.minute.is_wildcard {
      if self.hour.is_wildcard {
        parts.push("每分钟")
      } else {
        parts.push("的每分钟")
      }
    } else {
      match detect_uniform_step(self.minute.values, 0, 59) {
        Some(step) => parts.push("每隔 \{step} 分钟")
        None => {
          let names = self.minute.values.map(fn(m) { "\{pad2(m)}分" })
          if self.hour.is_wildcard {
            parts.push("每小时的第 " + join_strings(names, "、"))
          } else {
            parts.push(join_strings(names, "、"))
          }
        }
      }
    }
    if self.has_seconds {
      if self.second.is_wildcard {
        parts.push("每秒")
      } else {
        match detect_uniform_step(self.second.values, 0, 59) {
          Some(step) => parts.push("每隔 \{step} 秒")
          None => {
            let names = self.second.values.map(fn(s) { "\{pad2(s)}秒" })
            parts.push("第 " + join_strings(names, "、"))
          }
        }
      }
    }
  }
  join_strings(parts, " ") + " 执行"
}

///|
/// Produces a human-readable English description of this Cron expression,
/// including Quartz-style `L`, `W`, and `#` modifiers.
pub fn CronExpr::describe_en(self : CronExpr) -> String {
  let parts : Array[String] = []
  // Time of day
  if !self.hour.is_wildcard &&
    self.hour.values.length() == 1 &&
    !self.minute.is_wildcard &&
    self.minute.values.length() == 1 &&
    (!self.has_seconds || self.second.values.length() == 1) {
    let h = pad2(self.hour.values[0])
    let m = pad2(self.minute.values[0])
    if self.has_seconds {
      let s = pad2(self.second.values[0])
      parts.push("At \{h}:\{m}:\{s}")
    } else {
      parts.push("At \{h}:\{m}")
    }
  } else {
    if self.has_seconds {
      if self.second.is_wildcard {
        parts.push("Every second")
      } else {
        match detect_uniform_step(self.second.values, 0, 59) {
          Some(step) => parts.push("Every \{step} seconds")
          None => {
            let names = self.second.values.map(fn(s) { "\{s}" })
            parts.push("At second " + join_strings(names, ", "))
          }
        }
      }
    }
    if self.minute.is_wildcard {
      if !self.has_seconds {
        parts.push("Every minute")
      }
    } else {
      match detect_uniform_step(self.minute.values, 0, 59) {
        Some(step) => parts.push("Every \{step} minutes")
        None => {
          let names = self.minute.values.map(fn(m) { "\{m}" })
          parts.push("At minute " + join_strings(names, ", "))
        }
      }
    }
    if !self.hour.is_wildcard {
      match detect_uniform_step(self.hour.values, 0, 23) {
        Some(step) => parts.push("every \{step} hours")
        None => {
          let names = self.hour.values.map(fn(h) { "\{pad2(h)}:00" })
          parts.push("during " + join_strings(names, ", "))
        }
      }
    }
  }
  // Day of month
  if !self.day_of_month.is_wildcard {
    if self.day_of_month.values.length() > 0 {
      let names = self.day_of_month.values.map(fn(d) { "\{d}" })
      parts.push("on day " + join_strings(names, ", ") + " of the month")
    }
    for rule in self.day_of_month.specials {
      parts.push(describe_special_en(rule))
    }
  }
  // Day of week
  if !self.day_of_week.is_wildcard {
    let vals = self.day_of_week.values
    if vals.length() > 0 {
      if is_contiguous(vals) && vals.length() >= 3 {
        parts.push(
          "\{dow_name_en(vals[0])} through \{dow_name_en(vals[vals.length() - 1])}",
        )
      } else {
        let names = vals.map(dow_name_en)
        parts.push("on " + join_strings(names, ", "))
      }
    }
    for rule in self.day_of_week.specials {
      parts.push(describe_special_en(rule))
    }
  }
  // Month
  if !self.month.is_wildcard {
    let vals = self.month.values
    if is_contiguous(vals) && vals.length() >= 3 {
      parts.push(
        "in \{month_name_en(vals[0])} through \{month_name_en(vals[vals.length() - 1])}",
      )
    } else {
      let names = vals.map(month_name_en)
      parts.push("in " + join_strings(names, ", "))
    }
  }
  // Optional year
  match self.year {
    Some(yf) =>
      if !yf.is_wildcard {
        parts.push("in year \{yf.to_canonical_string()}")
      }
    None => ()
  }
  join_strings(parts, ", ")
}
