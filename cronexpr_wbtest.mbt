///|
test "whitebox: civil_from_days and days_from_civil edge years" {
  let dates = [
    (1970, 1, 1),
    (1999, 12, 31),
    (2000, 2, 29),
    (2024, 2, 29),
    (2026, 12, 23),
    (2100, 3, 1),
    (2400, 2, 29),
    (2999, 12, 31),
  ]
  for item in dates {
    let (y, m, d) = item
    let days = days_from_civil(y, m, d)
    let (ry, rm, rd) = civil_from_days(days)
    assert_eq((ry, rm, rd), (y, m, d))
  }
}

///|
test "whitebox: nearest_weekday_in_month boundary cases" {
  // 2027-05-01 is Saturday -> should move forward to Monday May 3 (not April 30)
  assert_eq(nearest_weekday_in_month(2027, 5, 1), 3)
  // 2027-01-31 is Sunday -> should move back to Friday Jan 29 (not Feb 1)
  assert_eq(nearest_weekday_in_month(2027, 1, 31), 29)
  // 2027-01-30 is Saturday -> Friday Jan 29
  assert_eq(nearest_weekday_in_month(2027, 1, 30), 29)
  // 2027-02-01 is Monday -> stays Feb 1
  assert_eq(nearest_weekday_in_month(2027, 2, 1), 1)
}
