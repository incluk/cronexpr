///|
test "audit exporters produce CSV, Markdown, NDJSON, and MisfireReport JSON" {
  let sched = @cronexpr.Scheduler::new()
  let _ = sched.add_job("backup", "0 2 * * *")
  let _ = sched.add_job("sync", "0 3 * * *")
  let s = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let e = match @cronexpr.DateTime::new(2026, 12, 24, 4, 0) {
    Ok(d) => d
    Err(err) => fail("\{err}")
  }
  let events = sched.timeline(s, e)
  assert_true(
    @cronexpr.export_timeline_csv(events).contains("2026-12-24 02:00:00,backup"),
  )
  assert_true(
    @cronexpr.export_timeline_markdown(events).contains(
      "| 1 | `2026-12-24 02:00:00` | `backup` |",
    ),
  )
  assert_true(
    @cronexpr.export_timeline_ndjson(events).contains("\"job\":\"sync\""),
  )

  let hourly = match @cronexpr.parse("0 * * * *") {
    Ok(v) => v
    Err(err) => fail("\{err}")
  }
  let rep = hourly.recover_misfires(s, e, @cronexpr.FireOnceNow)
  let j = rep.to_json()
  assert_true(j.contains("\"missed_count\":4"))
  assert_true(j.contains("\"skipped_count\":3"))
}
