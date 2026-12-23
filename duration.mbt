///|
/// Formats a non-negative duration in seconds into a concise English string
/// (e.g. `93784L` -> `"1d 2h 3m 4s"`).
pub fn format_duration_en(seconds : Int64) -> String {
  if seconds <= 0L {
    return "0s"
  }
  let days = seconds / 86400L
  let rem1 = seconds % 86400L
  let hours = rem1 / 3600L
  let rem2 = rem1 % 3600L
  let mins = rem2 / 60L
  let secs = rem2 % 60L
  let parts : Array[String] = []
  if days > 0L {
    parts.push("\{days}d")
  }
  if hours > 0L {
    parts.push("\{hours}h")
  }
  if mins > 0L {
    parts.push("\{mins}m")
  }
  if secs > 0L {
    parts.push("\{secs}s")
  }
  join_strings(parts, " ")
}

///|
/// Formats a non-negative duration in seconds into a concise Chinese string
/// (e.g. `93784L` -> `"1天 2小时 3分 4秒"`).
pub fn format_duration_zh(seconds : Int64) -> String {
  if seconds <= 0L {
    return "0秒"
  }
  let days = seconds / 86400L
  let rem1 = seconds % 86400L
  let hours = rem1 / 3600L
  let rem2 = rem1 % 3600L
  let mins = rem2 / 60L
  let secs = rem2 % 60L
  let parts : Array[String] = []
  if days > 0L {
    parts.push("\{days}天")
  }
  if hours > 0L {
    parts.push("\{hours}小时")
  }
  if mins > 0L {
    parts.push("\{mins}分")
  }
  if secs > 0L {
    parts.push("\{secs}秒")
  }
  join_strings(parts, " ")
}

///|
/// Returns an English countdown string until the next trigger after `now` (e.g. `"in 2h 30m"`).
pub fn CronExpr::countdown_en(self : CronExpr, now : DateTime) -> String? {
  match self.time_until_next(now) {
    Some(secs) => Some("in " + format_duration_en(secs))
    None => None
  }
}

///|
/// Returns a Chinese countdown string until the next trigger after `now` (e.g. `"2小时 30分后"`).
pub fn CronExpr::countdown_zh(self : CronExpr, now : DateTime) -> String? {
  match self.time_until_next(now) {
    Some(secs) => Some(format_duration_zh(secs) + "后")
    None => None
  }
}
