///|
test "solar_term_date computes exact Qingming, Lichun, and Dongzhi dates across years" {
  // Exact Purple Mountain Observatory dates:
  // Qingming: 2024-04-04, 2025-04-04, 2026-04-05, 2027-04-05, 2028-04-04
  assert_eq(
    @cronexpr.solar_term_date(2024, @cronexpr.Qingming).map(fn(d) { d.format() }),
    Ok("2024-04-04"),
  )
  assert_eq(
    @cronexpr.solar_term_date(2025, @cronexpr.Qingming).map(fn(d) { d.format() }),
    Ok("2025-04-04"),
  )
  assert_eq(
    @cronexpr.solar_term_date(2026, @cronexpr.Qingming).map(fn(d) { d.format() }),
    Ok("2026-04-05"),
  )
  assert_eq(
    @cronexpr.solar_term_date(2027, @cronexpr.Qingming).map(fn(d) { d.format() }),
    Ok("2027-04-05"),
  )
  assert_eq(
    @cronexpr.solar_term_date(2028, @cronexpr.Qingming).map(fn(d) { d.format() }),
    Ok("2028-04-04"),
  )

  // Lichun 2025-02-03, 2026-02-04; Dongzhi 2024-12-21, 2026-12-22
  assert_eq(
    @cronexpr.solar_term_date(2025, @cronexpr.Lichun).map(fn(d) { d.format() }),
    Ok("2025-02-03"),
  )
  assert_eq(
    @cronexpr.solar_term_date(2026, @cronexpr.Lichun).map(fn(d) { d.format() }),
    Ok("2026-02-04"),
  )
  assert_eq(
    @cronexpr.solar_term_date(2024, @cronexpr.Dongzhi).map(fn(d) { d.format() }),
    Ok("2024-12-21"),
  )
  assert_eq(
    @cronexpr.solar_term_date(2026, @cronexpr.Dongzhi).map(fn(d) { d.format() }),
    Ok("2026-12-22"),
  )

  // Reverse lookup & HolidayCalendar::cn_with_qingming
  let qm2027 = match @cronexpr.Date::new(2027, 4, 5) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(@cronexpr.solar_term_on(qm2027), Some(@cronexpr.Qingming))
  // 2027-04-05 is Monday! Plain cn_fixed() wouldn't know Qingming is a holiday,
  // whereas cn_with_qingming(2027) marks Monday 2027-04-05 as a statutory holiday!
  let cal = @cronexpr.HolidayCalendar::cn_with_qingming(2027)
  assert_true(cal.is_holiday(qm2027))
}
