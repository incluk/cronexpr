///|
test "Scheduler rank_by_frequency orders jobs from hottest to coldest" {
  let sched = @cronexpr.Scheduler::new()
  let _ = sched.add_job("daily-backup", "0 2 * * *")
  let _ = sched.add_job("health-check", "*/5 * * * *")
  let _ = sched.add_job("hourly-sync", "0 * * * *")
  let s = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let e = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59, second=59) {
    Ok(d) => d
    Err(err) => fail("\{err}")
  }
  let ranked = sched.rank_by_frequency(s, e)
  assert_eq(ranked.length(), 3)
  assert_eq(ranked[0].name, "health-check")
  assert_eq(ranked[0].runs_in_window, 288)
  assert_eq(ranked[1].name, "hourly-sync")
  assert_eq(ranked[1].runs_in_window, 24)
  assert_eq(ranked[2].name, "daily-backup")
  assert_eq(ranked[2].runs_in_window, 1)
}
