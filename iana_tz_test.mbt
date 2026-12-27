///|
test "IanaZone America/New_York handles Spring-Forward gap (SkipGap vs ShiftForward)" {
  let ny = match @cronexpr.IanaZone::parse("America/New_York") {
    Ok(z) => z
    Err(e) => fail("\{e}")
  }
  // In 2027, US DST starts on Sunday 2027-03-14 at 02:00 EST -> jumps to 03:00 EDT (-04:00)
  // Schedule: daily at 02:30 local time
  let expr = match @cronexpr.parse("30 2 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  // Starting from 2027-03-13 12:00 UTC (07:00 EST on March 13)
  let base_utc = match @cronexpr.DateTime::new(2027, 3, 13, 12, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // With SkipGap (default): March 14 02:30 does not exist -> skips to March 15 02:30 EDT (-04:00 = 06:30 UTC)
  match expr.next_in_iana(base_utc, ny, gap_policy=@cronexpr.SkipGap) {
    Some((u_dt, z_dt)) => {
      assert_eq(z_dt.format(), "2027-03-15T02:30:00-04:00")
      assert_eq(u_dt.format(), "2027-03-15 06:30:00")
    }
    None => fail("expected March 15")
  }
  // With ShiftForward: March 14 02:30 gap shifts to 2027-03-14T03:00:00-04:00 (07:00 UTC)!
  match expr.next_in_iana(base_utc, ny, gap_policy=@cronexpr.ShiftForward) {
    Some((u_dt, z_dt)) => {
      assert_eq(z_dt.format(), "2027-03-14T03:00:00-04:00")
      assert_eq(u_dt.format(), "2027-03-14 07:00:00")
    }
    None => fail("expected shifted March 14 03:00 EDT")
  }
}

///|
test "IanaZone Fall-Back fold fires once and Southern-Hemisphere Australia/Sydney DST works" {
  let ny = @cronexpr.AmericaNewYork
  // In 2027, US DST ends on Sunday 2027-11-07 at 02:00 EDT -> falls back to 01:00 EST
  // 01:30 occurs twice (05:30 UTC in EDT, and 06:30 UTC in EST). Cron fires once on first!
  let expr = match @cronexpr.parse("30 1 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let base_utc = match @cronexpr.DateTime::new(2027, 11, 7, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let runs = expr.next_n_in_iana(base_utc, ny, 2)
  assert_eq(runs[0].1.format(), "2027-11-07T01:30:00-04:00")
  assert_eq(runs[0].0.format(), "2027-11-07 05:30:00")
  // Next run is Nov 8 01:30 EST (-05:00 = 06:30 UTC), NOT a duplicate on Nov 7!
  assert_eq(runs[1].1.format(), "2027-11-08T01:30:00-05:00")
  assert_eq(runs[1].0.format(), "2027-11-08 06:30:00")

  // Australia/Sydney: January is summer DST (+11:00), July is winter standard (+10:00)
  let syd = @cronexpr.AustraliaSydney
  let jan_utc = match @cronexpr.DateTime::new(2027, 1, 15, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let jul_utc = match @cronexpr.DateTime::new(2027, 7, 15, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  match syd.utc_to_local(jan_utc) {
    Ok(z) => assert_eq(z.format(), "2027-01-15T11:00:00+11:00")
    Err(e) => fail("\{e}")
  }
  match syd.utc_to_local(jul_utc) {
    Ok(z) => assert_eq(z.format(), "2027-07-15T10:00:00+10:00")
    Err(e) => fail("\{e}")
  }
}
