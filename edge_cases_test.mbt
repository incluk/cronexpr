///|
test "edge case: Sunday alias 7 in ranges (5-7) and standalone" {
  let e1 = match @cronexpr.parse("0 10 * * 7") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let e2 = match @cronexpr.parse("0 10 * * SUN") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(e1.equivalent(e2))

  let fri_to_sun = match @cronexpr.parse("0 10 * * 5-7") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  // 2026-12-25 Fri, 26 Sat, 27 Sun
  let start = match @cronexpr.DateTime::new(2026, 12, 25, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let runs = fri_to_sun.next_n(start, 3)
  assert_eq(runs[0].format(), "2026-12-25 10:00:00")
  assert_eq(runs[1].format(), "2026-12-26 10:00:00")
  assert_eq(runs[2].format(), "2026-12-27 10:00:00")
}

///|
test "edge case: year 1970 lower bound and 2999 upper bound" {
  let expr = match @cronexpr.parse("* * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let min_dt = match @cronexpr.DateTime::new(1970, 1, 1, 0, 0, second=0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(expr.prev(min_dt), None)
  let max_dt = match @cronexpr.DateTime::new(2999, 12, 31, 23, 59, second=59) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(expr.next(max_dt), None)
  assert_eq(expr.next_n(min_dt, 0).length(), 0)
  assert_eq(expr.prev_n(max_dt, 0).length(), 0)
}

///|
test "edge case: empty scheduler, zero-misfire recovery, and L-30 in February" {
  let sched = @cronexpr.Scheduler::new()
  let now = match @cronexpr.DateTime::new(2026, 12, 24, 12, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(sched.next_due(now).length(), 0)
  assert_eq(sched.detect_conflicts(now, now).length(), 0)
  assert_false(sched.remove_job("nonexistent"))
  assert_false(sched.set_enabled("nonexistent", false))

  // No downtime => 0 missed runs
  let expr = match @cronexpr.parse("0 9 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let report = expr.recover_misfires(now, now, @cronexpr.FireAllMissed)
  assert_eq(report.missed_triggers.length(), 0)
  assert_eq(report.action_triggers.length(), 0)

  // L-30 only exists in 31-day months (day 1), never in Feb (28-30 < 1)
  let l30 = match @cronexpr.parse("0 0 L-30 * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let feb1 = match @cronexpr.DateTime::new(2027, 2, 1, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // Should skip Feb (28 days) and trigger on March 1 (31 - 30 = 1)
  match l30.next(feb1) {
    Some(dt) => assert_eq(dt.format(), "2027-03-01 00:00:00")
    None => fail("expected 2027-03-01")
  }
}
