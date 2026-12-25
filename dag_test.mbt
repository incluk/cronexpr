///|
test "ScheduleDag topological sort, cycle detection, and ordering audit" {
  let dag = @cronexpr.ScheduleDag::new()
  assert_eq(dag.add_job("extract", "0 1 * * *", duration_seconds=2400L), Ok(()))
  assert_eq(
    dag.add_job("transform", "30 1 * * *", duration_seconds=600L, depends_on=[
      "extract",
    ]),
    Ok(()),
  )
  assert_eq(
    dag.add_job("load", "0 2 * * *", duration_seconds=300L, depends_on=[
      "transform",
    ]),
    Ok(()),
  )
  assert_eq(dag.topological_order(), Ok(["extract", "transform", "load"]))

  // extract runs 01:00..01:40 (2400s), but transform starts at 01:30 -> ordering violation!
  let s = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let e = match @cronexpr.DateTime::new(2026, 12, 24, 4, 0) {
    Ok(d) => d
    Err(err) => fail("\{err}")
  }
  let warnings = dag.audit_ordering(s, e)
  assert_eq(warnings.length(), 1)
  assert_eq(warnings[0].upstream, "extract")
  assert_eq(warnings[0].downstream, "transform")

  // Cycle detection
  let cyc = @cronexpr.ScheduleDag::new()
  let _ = cyc.add_job("a", "0 * * * *", depends_on=["b"])
  let _ = cyc.add_job("b", "0 * * * *", depends_on=["a"])
  assert_true(cyc.topological_order() is Err(_))
}
