///|
test "expand_hashed_cron deterministically resolves H, H/n, and H(a-b)" {
  let a1 = match
    @cronexpr.expand_hashed_cron("H/15 H(1-4) * * 1-5", "svc-auth") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let a2 = match
    @cronexpr.expand_hashed_cron("H/15 H(1-4) * * 1-5", "svc-auth") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  // Same seed => identical schedule
  assert_true(a1.equivalent(a2))
  // Minute has 4 values spaced by 15
  assert_eq(a1.minute_field().values().length(), 4)
  // Hour is a single value in [1, 4]
  let hrs = a1.hour_field().values()
  assert_eq(hrs.length(), 1)
  assert_true(hrs[0] >= 1 && hrs[0] <= 4)

  // Invalid range H(10-5) rejected
  assert_true(
    @cronexpr.expand_hashed_cron("H(10-5) * * * *", "svc-auth") is Err(_),
  )
}
