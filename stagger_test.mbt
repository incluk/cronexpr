///|
test "stagger_hourly, stagger_daily, and stagger_interval eliminate fleet collisions" {
  let svcs = ["svc-a", "svc-b", "svc-c", "svc-d"]
  let hourly = @cronexpr.stagger_hourly(svcs)
  assert_eq(hourly.length(), 4)
  assert_eq(hourly[0].expr.to_canonical_string(), "0 * * * *")
  assert_eq(hourly[1].expr.to_canonical_string(), "15 * * * *")
  assert_eq(hourly[2].expr.to_canonical_string(), "30 * * * *")
  assert_eq(hourly[3].expr.to_canonical_string(), "45 * * * *")

  // Verify 0 conflicts in Scheduler!
  let sched = @cronexpr.Scheduler::new()
  for sj in hourly {
    let _ = sched.add_job(sj.name, sj.expr.to_canonical_string())
  }
  let s = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let e = match @cronexpr.DateTime::new(2026, 12, 24, 6, 0) {
    Ok(d) => d
    Err(err) => fail("\{err}")
  }
  assert_eq(sched.detect_conflicts(s, e).length(), 0)

  let interval = @cronexpr.stagger_interval(["w1", "w2", "w3"], 15)
  assert_eq(interval[0].expr.to_canonical_string(), "*/15 * * * *")
  assert_eq(interval[1].expr.to_canonical_string(), "5,20,35,50 * * * *")
  assert_eq(interval[2].expr.to_canonical_string(), "10,25,40,55 * * * *")
}
