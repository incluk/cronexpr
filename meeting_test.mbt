///|
test "find_global_meeting_hours and suggest_global_standup_cron across UTC, CET, and CST" {
  let utc = @cronexpr.TimeZone::utc()
  let cet = match @cronexpr.TimeZone::parse("+01:00") {
    Ok(t) => t
    Err(e) => fail("\{e}")
  }
  let cst = match @cronexpr.TimeZone::parse("+08:00") {
    Ok(t) => t
    Err(e) => fail("\{e}")
  }
  // UTC 09:00 = CET 10:00 = CST 17:00 => UTC hour 9 is the exact overlap!
  let hours = @cronexpr.find_global_meeting_hours([utc, cet, cst])
  assert_eq(hours, [9])
  match @cronexpr.suggest_global_standup_cron([utc, cet, cst]) {
    Ok(expr) => assert_eq(expr.to_canonical_string(), "0 9 * * 1-5")
    Err(e) => fail("\{e}")
  }

  // CST (+08:00) and PST (-08:00) overlap at UTC 01:00 (CST 09:00, PST 17:00)
  let pst = match @cronexpr.TimeZone::parse("PST") {
    Ok(t) => t
    Err(e) => fail("\{e}")
  }
  assert_eq(@cronexpr.find_global_meeting_hours([cst, pst]), [1])
  // Three-continent spread (UTC, CST +08:00, PST -08:00) has no 09..18 overlap
  assert_eq(@cronexpr.find_global_meeting_hours([utc, cst, pst]).length(), 0)
  assert_true(@cronexpr.suggest_global_standup_cron([utc, cst, pst]) is Err(_))
}
