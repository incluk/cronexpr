///|
test "HolidayCalendar CN fixed holidays and business day navigation" {
  let cal = @cronexpr.HolidayCalendar::cn_fixed()
  // 2027-01-01 is Friday (New Year holiday) -> next business day is Monday 2027-01-04
  let ny = match @cronexpr.Date::new(2027, 1, 1) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_true(cal.is_holiday(ny))
  assert_false(cal.is_business_day(ny))
  match cal.next_business_day(ny) {
    Some(bd) => assert_eq(bd.format(), "2027-01-04")
    None => fail("expected 2027-01-04")
  }
  // Previous business day before 2027-01-01 is Thursday 2026-12-31
  match cal.prev_business_day(ny) {
    Some(bd) => assert_eq(bd.format(), "2026-12-31")
    None => fail("expected 2026-12-31")
  }
}

///|
test "CronExpr next_with_calendar Skip vs NextBusinessDay vs PrevBusinessDay" {
  let cal = @cronexpr.HolidayCalendar::cn_fixed()
  let expr = match @cronexpr.parse("0 9 1 * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let base = match @cronexpr.DateTime::new(2026, 12, 25, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // 2027-01-01 is New Year (holiday):
  // Skip -> jumps to 2027-02-01 (Monday, business day)
  match expr.next_with_calendar(base, cal, @cronexpr.Skip) {
    Some(dt) => assert_eq(dt.format(), "2027-02-01 09:00:00")
    None => fail("expected 2027-02-01")
  }
  // NextBusinessDay -> rolls Jan 1 to Jan 4
  match expr.next_with_calendar(base, cal, @cronexpr.NextBusinessDay) {
    Some(dt) => assert_eq(dt.format(), "2027-01-04 09:00:00")
    None => fail("expected 2027-01-04")
  }
  // PrevBusinessDay -> rolls Jan 1 back to Dec 31
  match expr.next_with_calendar(base, cal, @cronexpr.PrevBusinessDay) {
    Some(dt) => assert_eq(dt.format(), "2026-12-31 09:00:00")
    None => fail("expected 2026-12-31")
  }
}
