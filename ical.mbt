///|
fn ical_dow_code(d : Int32) -> String {
  match d {
    0 => "SU"
    1 => "MO"
    2 => "TU"
    3 => "WE"
    4 => "TH"
    5 => "FR"
    6 => "SA"
    _ => ""
  }
}

///|
fn format_ics_utc_timestamp(dt : DateTime) -> String {
  "\{pad4(dt.year)}\{pad2(dt.month)}\{pad2(dt.day)}T\{pad2(dt.hour)}\{pad2(dt.minute)}\{pad2(dt.second)}Z"
}

///|
/// Converts a `CronExpr` into an RFC 5545 `RRULE` string where representable
/// (e.g. `0 9 * * 1-5` -> `FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;BYHOUR=9;BYMINUTE=0;BYSECOND=0`).
pub fn CronExpr::to_rrule(self : CronExpr) -> Result[String, CronError] {
  if !self.day_of_month.is_wildcard && !self.day_of_week.is_wildcard {
    return Err(
      InvalidFieldValue(
        "rrule", "cannot map combined DOM+DOW OR semantics directly to a single RRULE",
      ),
    )
  }
  let parts : Array[String] = []
  // Choose most natural RFC 5545 FREQ
  let freq = if !self.month.is_wildcard {
    "YEARLY"
  } else if !self.day_of_month.is_wildcard {
    "MONTHLY"
  } else if !self.day_of_week.is_wildcard {
    "WEEKLY"
  } else if !self.hour.is_wildcard {
    "DAILY"
  } else if !self.minute.is_wildcard {
    "HOURLY"
  } else {
    "MINUTELY"
  }
  parts.push("FREQ=\{freq}")
  if !self.month.is_wildcard {
    parts.push("BYMONTH=" + ints_to_csv(self.month.values))
  }
  if !self.day_of_month.is_wildcard {
    let dom_items : Array[String] = self.day_of_month.values.map(fn(d) {
      "\{d}"
    })
    for rule in self.day_of_month.specials {
      match rule {
        LastDayOfMonth => dom_items.push("-1")
        LastDayOffset(n) => dom_items.push("-\{n + 1}")
        _ =>
          return Err(
            InvalidFieldValue(
              "rrule", "nearest-weekday/LW modifier has no direct single-RRULE equivalent",
            ),
          )
      }
    }
    parts.push("BYMONTHDAY=" + join_strings(dom_items, ","))
  }
  if !self.day_of_week.is_wildcard {
    let dow_items : Array[String] = self.day_of_week.values.map(ical_dow_code)
    for rule in self.day_of_week.specials {
      match rule {
        LastDowOfMonth(d) => dow_items.push("-1\{ical_dow_code(d)}")
        NthDowOfMonth(d, n) => dow_items.push("\{n}\{ical_dow_code(d)}")
        _ => ()
      }
    }
    parts.push("BYDAY=" + join_strings(dow_items, ","))
  }
  if !self.hour.is_wildcard {
    parts.push("BYHOUR=" + ints_to_csv(self.hour.values))
  }
  if !self.minute.is_wildcard {
    parts.push("BYMINUTE=" + ints_to_csv(self.minute.values))
  }
  if self.second.values.length() > 0 && !self.second.is_wildcard {
    parts.push("BYSECOND=" + ints_to_csv(self.second.values))
  }
  Ok(join_strings(parts, ";"))
}

///|
/// Exports the next `count` upcoming occurrences after `start` as a standards-compliant
/// RFC 5545 iCalendar (`.ics`) document importable into Google/Apple/Outlook/Feishu Calendar.
pub fn CronExpr::to_ics_calendar(
  self : CronExpr,
  title : String,
  start : DateTime,
  count : Int32,
  duration_minutes~ : Int32 = 30,
) -> String {
  let runs = self.next_n(start, count)
  let sb = StringBuilder()
  sb.write_string("BEGIN:VCALENDAR\r\n")
  sb.write_string("VERSION:2.0\r\n")
  sb.write_string("PRODID:-//incluk/cronexpr//MoonBit Cron Engine//EN\r\n")
  sb.write_string("CALSCALE:GREGORIAN\r\n")
  let dur_secs = (if duration_minutes > 0 { duration_minutes } else { 1 }).to_int64() *
    60L
  let desc = self.describe_en()
  for i = 0; i < runs.length(); i = i + 1 {
    let dt_start = runs[i]
    let dt_end = match dt_start.add_seconds(dur_secs) {
      Ok(d) => d
      Err(_) => dt_start
    }
    let start_s = format_ics_utc_timestamp(dt_start)
    let end_s = format_ics_utc_timestamp(dt_end)
    sb.write_string("BEGIN:VEVENT\r\n")
    sb.write_string("UID:cronexpr-\{start_s}-\{i}@incluk\r\n")
    sb.write_string("DTSTAMP:\{start_s}\r\n")
    sb.write_string("DTSTART:\{start_s}\r\n")
    sb.write_string("DTEND:\{end_s}\r\n")
    sb.write_string("SUMMARY:\{title}\r\n")
    sb.write_string("DESCRIPTION:\{desc} (\{self.to_canonical_string()})\r\n")
    sb.write_string("END:VEVENT\r\n")
  }
  sb.write_string("END:VCALENDAR\r\n")
  sb.to_string()
}
