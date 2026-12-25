///|
/// Finds all UTC hours (`0..23`) during which EVERY time zone in `zones`
/// is simultaneously inside its local working hours `[work_start, work_end)` (default 09:00..18:00).
pub fn find_global_meeting_hours(
  zones : Array[TimeZone],
  work_start~ : Int32 = 9,
  work_end~ : Int32 = 18,
) -> Array[Int32] {
  let valid_utc : Array[Int32] = []
  if zones.length() == 0 ||
    work_start < 0 ||
    work_end > 24 ||
    work_start >= work_end {
    return valid_utc
  }
  for utc_h = 0; utc_h < 24; utc_h = utc_h + 1 {
    let mut all_ok = true
    for tz in zones {
      let local_mins = (utc_h * 60 + tz.offset_minutes() + 1440 * 2) % 1440
      let local_h = local_mins / 60
      if local_h < work_start || local_h >= work_end {
        all_ok = false
        break
      }
    }
    if all_ok {
      valid_utc.push(utc_h)
    }
  }
  valid_utc
}

///|
/// Suggests a weekday standup `CronExpr` in UTC (`0 <utc_hour> * * 1-5`)
/// that falls inside local working hours `[work_start, work_end)` for every zone in `zones`.
/// Returns `Err` if no overlapping working hour exists across the given time zones.
pub fn suggest_global_standup_cron(
  zones : Array[TimeZone],
  work_start~ : Int32 = 9,
  work_end~ : Int32 = 18,
) -> Result[CronExpr, CronError] {
  let hours = find_global_meeting_hours(zones, work_start~, work_end~)
  if hours.length() == 0 {
    return Err(
      InvalidTimeZone("no overlapping working hour across the given time zones"),
    )
  }
  // Pick the middle overlapping hour for best comfort across zones
  let chosen = hours[hours.length() / 2]
  parse("0 \{chosen} * * 1-5")
}
