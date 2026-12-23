///|
test "deterministic jitter is reproducible and stays within bounds" {
  let expr = match @cronexpr.parse("0 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let now = match @cronexpr.DateTime::new(2026, 12, 24, 0, 10) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let base = match expr.next(now) {
    Some(d) => d
    None => fail("expected next")
  }
  let j1 = match expr.next_with_jitter(now, 300, "worker-a") {
    Some(d) => d
    None => fail("expected jittered")
  }
  let j2 = match expr.next_with_jitter(now, 300, "worker-a") {
    Some(d) => d
    None => fail("expected jittered")
  }
  // Same key -> identical deterministic jitter
  assert_eq(j1, j2)
  let delta = j1.diff_seconds(base)
  assert_true(delta >= 0L && delta <= 300L)
  // Different key -> spreads across the jitter window
  let jb = match expr.next_with_jitter(now, 300, "worker-b") {
    Some(d) => d
    None => fail("expected jittered")
  }
  assert_true(jb.diff_seconds(base) >= 0L && jb.diff_seconds(base) <= 300L)
}

///|
test "Scheduler jittered_timeline spreads colliding jobs" {
  let sched = @cronexpr.Scheduler::new()
  let _ = sched.add_job("job-alpha", "0 2 * * *")
  let _ = sched.add_job("job-beta", "0 2 * * *")
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 3, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(sched.detect_conflicts(start, end).length(), 1)
  let spread = sched.jittered_timeline(start, end, 600)
  assert_eq(spread.length(), 2)
  assert_true(spread[0].at != spread[1].at)
}
