///|
test "CronRuntime tick, misfire catchup, exponential retry backoff, and snapshot persistence" {
  let t0 = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let rt = @cronexpr.CronRuntime::new(t0)
  assert_eq(
    rt.register_job(
      "etl-sync",
      "0 * * * *",
      misfire_policy=@cronexpr.FireOnceNow,
      retry_delays_seconds=[30, 120],
    ),
    Ok(()),
  )
  assert_eq(
    rt.next_wakeup().map(fn(d) { d.format() }),
    Some("2026-12-24 01:00:00"),
  )

  // Normal tick at 01:00 -> 1 ScheduledRun
  let t1 = match @cronexpr.DateTime::new(2026, 12, 24, 1, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let d1 = rt.tick(t1)
  assert_eq(d1.length(), 1)
  assert_eq(d1[0].kind, @cronexpr.ScheduledRun)

  // Report failure at 01:00 -> schedules retry #1 at 01:00:30!
  let retry1 = rt.report_failure("etl-sync", t1)
  assert_eq(retry1.map(fn(d) { d.format() }), Some("2026-12-24 01:00:30"))
  assert_eq(
    rt.next_wakeup().map(fn(d) { d.format() }),
    Some("2026-12-24 01:00:30"),
  )

  // Tick at 01:00:30 -> fires RetryAttempt(1)
  let t1_retry = match @cronexpr.DateTime::new(2026, 12, 24, 1, 0, second=30) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let d_retry = rt.tick(t1_retry)
  assert_eq(d_retry.length(), 1)
  assert_eq(d_retry[0].kind, @cronexpr.RetryAttempt(1))
  assert_true(rt.report_success("etl-sync"))

  // Outage jump to 04:15 -> missed 02:00, 03:00, 04:00 => FireOnceNow emits 1 MisfireCatchup!
  let t4 = match @cronexpr.DateTime::new(2026, 12, 24, 4, 15) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let d4 = rt.tick(t4)
  assert_eq(d4.length(), 1)
  assert_eq(d4[0].kind, @cronexpr.MisfireCatchup)

  // Export & import snapshot roundtrip preserves exact counters and next_wakeup
  let snap = rt.export_snapshot()
  let restored = match @cronexpr.CronRuntime::import_snapshot(snap) {
    Ok(r) => r
    Err(e) => fail("\{e}")
  }
  assert_eq(restored.clock(), rt.clock())
  assert_eq(restored.next_wakeup(), rt.next_wakeup())
  assert_eq(restored.job_stats("etl-sync"), Some((3, 1, 0)))
}
