///|
test "Scheduler find_idle_windows and longest_idle_window locate safe deploy slots" {
  let sched = @cronexpr.Scheduler::new()
  let _ = sched.add_job("morning", "0 9 * * *")
  let _ = sched.add_job("noon", "0 12 * * *")
  let _ = sched.add_job("evening", "0 20 * * *")
  let s = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let e = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59) {
    Ok(d) => d
    Err(err) => fail("\{err}")
  }
  // Gaps: [00:00..09:00]=9h, [09:00..12:00]=3h, [12:00..20:00]=8h, [20:00..23:59]=3h59m
  let gaps = sched.find_idle_windows(s, e, min_gap_seconds=14400L) // >= 4h
  assert_eq(gaps.length(), 2)
  match sched.longest_idle_window(s, e) {
    Some(best) => {
      assert_eq(best.start.format(), "2026-12-24 00:00:00")
      assert_eq(best.end.format(), "2026-12-24 09:00:00")
      assert_eq(best.duration_seconds, 32400L)
    }
    None => fail("expected idle window")
  }
}
