///|
test "to_rrule converts standard and Quartz Cron expressions to RFC 5545 RRULE" {
  let e1 = match @cronexpr.parse("0 9 * * 1-5") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(
    e1.to_rrule(),
    Ok("FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;BYHOUR=9;BYMINUTE=0;BYSECOND=0"),
  )
  let e2 = match @cronexpr.parse("0 23 L * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(
    e2.to_rrule(),
    Ok("FREQ=MONTHLY;BYMONTHDAY=-1;BYHOUR=23;BYMINUTE=0;BYSECOND=0"),
  )
  let e3 = match @cronexpr.parse("0 10 ? * MON#2") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(
    e3.to_rrule(),
    Ok("FREQ=WEEKLY;BYDAY=2MO;BYHOUR=10;BYMINUTE=0;BYSECOND=0"),
  )
}

///|
test "to_ics_calendar generates valid RFC 5545 VCALENDAR with VEVENT entries" {
  let expr = match @cronexpr.parse("0 9 * * MON-FRI") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let base = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let ics = expr.to_ics_calendar("Daily Standup", base, 2, duration_minutes=15)
  assert_true(ics.contains("BEGIN:VCALENDAR"))
  assert_true(ics.contains("SUMMARY:Daily Standup"))
  assert_true(ics.contains("DTSTART:20261224T090000Z"))
  assert_true(ics.contains("DTEND:20261224T091500Z"))
  assert_true(ics.contains("DTSTART:20261225T090000Z"))
  assert_true(ics.contains("END:VCALENDAR"))
}
