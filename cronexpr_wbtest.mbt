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

///|
test "whitebox: UInt64 bitmask ctz/clz and year binary-search equivalence" {
  let expr = match parse("5,20,35,50 9-17/2 1,15,31 * MON-FRI") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  assert_true(expr.minute.bitmask() is Some(_))
  assert_eq(expr.minute.next_ge(0), Some(5))
  assert_eq(expr.minute.next_ge(5), Some(5))
  assert_eq(expr.minute.next_ge(6), Some(20))
  assert_eq(expr.minute.next_ge(51), None)
  assert_eq(expr.minute.prev_le(59), Some(50))
  assert_eq(expr.minute.prev_le(35), Some(35))
  assert_eq(expr.minute.prev_le(34), Some(20))
  assert_eq(expr.minute.prev_le(4), None)

  // Year field (1970..2999) uses binary search path (no 64-bit bitmask)
  let q7 = match parse("0 0 12 1 1 ? 2028,2032,2036") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  match q7.year {
    Some(yf) => {
      assert_eq(yf.bitmask(), None)
      assert_true(yf.contains(2032))
      assert_false(yf.contains(2030))
      assert_eq(yf.next_ge(2029), Some(2032))
      assert_eq(yf.next_ge(2037), None)
      assert_eq(yf.prev_le(2035), Some(2032))
      assert_eq(yf.prev_le(2027), None)
    }
    None => fail("expected year field")
  }
}
