///|
test "preset constructors produce expected canonical schedules" {
  match @cronexpr.every_n_minutes(10) {
    Ok(e) => assert_eq(e.to_canonical_string(), "*/10 * * * *")
    Err(err) => fail("\{err}")
  }
  match @cronexpr.daily_at(2, 30) {
    Ok(e) => assert_eq(e.to_canonical_string(), "30 2 * * *")
    Err(err) => fail("\{err}")
  }
  match @cronexpr.weekdays_at(9, 0) {
    Ok(e) => assert_eq(e.to_canonical_string(), "0 9 * * 1-5")
    Err(err) => fail("\{err}")
  }
  match @cronexpr.month_end_at(23, 59) {
    Ok(e) => assert_eq(e.to_canonical_string(), "59 23 L * *")
    Err(err) => fail("\{err}")
  }
  match @cronexpr.business_hours_every(15) {
    Ok(e) => assert_eq(e.to_canonical_string(), "*/15 9-17 * * 1-5")
    Err(err) => fail("\{err}")
  }
  assert_true(@cronexpr.daily_at(25, 0) is Err(_))
}
