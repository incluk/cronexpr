///|
test "recover_misfires handles IgnoreMissed, FireOnceNow, and FireAllMissed" {
  let expr = match @cronexpr.parse("0 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let last_run = match @cronexpr.DateTime::new(2026, 12, 24, 1, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let now = match @cronexpr.DateTime::new(2026, 12, 24, 4, 15) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // Missed: 02:00, 03:00, 04:00 (3 runs)
  let r_ignore = expr.recover_misfires(last_run, now, @cronexpr.IgnoreMissed)
  assert_eq(r_ignore.missed_triggers.length(), 3)
  assert_eq(r_ignore.action_triggers.length(), 0)
  assert_eq(r_ignore.skipped_count, 3)
  assert_eq(
    r_ignore.next_regular_run.map(fn(d) { d.format() }),
    Some("2026-12-24 05:00:00"),
  )

  let r_once = expr.recover_misfires(last_run, now, @cronexpr.FireOnceNow)
  assert_eq(r_once.action_triggers, [now])
  assert_eq(r_once.skipped_count, 2)

  let r_all = expr.recover_misfires(last_run, now, @cronexpr.FireAllMissed)
  assert_eq(r_all.action_triggers.length(), 3)
  assert_eq(r_all.skipped_count, 0)
}
