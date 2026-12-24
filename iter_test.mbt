///|
test "CronIter peek, skip, take, and take_until" {
  let expr = match @cronexpr.parse("0 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 8, 30) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let it = expr.iter_from(start)
  assert_eq(it.peek().map(fn(d) { d.format() }), Some("2026-12-24 09:00:00"))
  // Peek does not advance
  assert_eq(it.next().map(fn(d) { d.format() }), Some("2026-12-24 09:00:00"))
  // Skip 10:00 and 11:00
  assert_eq(it.skip(2), 2)
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 14, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let rest = it.take_until(end)
  assert_eq(rest.length(), 3)
  assert_eq(rest[0].format(), "2026-12-24 12:00:00")
  assert_eq(rest[2].format(), "2026-12-24 14:00:00")
}

///|
test "CronRevIter and FilteredCronIter with calendar and blackouts" {
  let expr = match @cronexpr.parse("0 9 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let base = match @cronexpr.DateTime::new(2026, 12, 31, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let rev = expr.rev_iter_from(base).take(2)
  assert_eq(rev[0].format(), "2026-12-30 09:00:00")
  assert_eq(rev[1].format(), "2026-12-29 09:00:00")

  // Skip CN holidays (Jan 1) + blackout Dec 31
  let cal = @cronexpr.HolidayCalendar::cn_fixed()
  let b_start = match @cronexpr.DateTime::new(2026, 12, 31, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let b_end = match @cronexpr.DateTime::new(2026, 12, 31, 23, 59) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let win = match @cronexpr.TimeWindow::new("Year-End Freeze", b_start, b_end) {
    Ok(w) => w
    Err(e) => fail("\{e}")
  }
  let filtered = expr.filtered_iter_from(
    base,
    calendar=Some(cal),
    policy=@cronexpr.Skip,
    blackouts=[win],
  )
  // Dec 31 frozen, Jan 1 holiday, Jan 2-3 weekend -> next valid is Monday Jan 4
  let runs = filtered.take(1)
  assert_eq(runs.length(), 1)
  assert_eq(runs[0].format(), "2027-01-04 09:00:00")
}
