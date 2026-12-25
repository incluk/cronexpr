///|
test "find_duplicate_schedules groups semantically equivalent jobs" {
  let sched = @cronexpr.Scheduler::new()
  let _ = sched.add_job("a", "@daily")
  let _ = sched.add_job("b", "0 0 * * *")
  let _ = sched.add_job("c", "0 0 0 * * *")
  let _ = sched.add_job("d", "0 9 * * *")
  let groups = sched.find_duplicate_schedules()
  assert_eq(groups.length(), 1)
  assert_eq(groups[0].canonical, "0 0 * * *")
  assert_eq(groups[0].job_names, ["a", "b", "c"])
}

///|
test "jaccard_similarity_bps measures trigger overlap accurately" {
  let e1 = match @cronexpr.parse("0 9,12 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let e2 = match @cronexpr.parse("0 9,15 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let s = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let e = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59) {
    Ok(d) => d
    Err(err) => fail("\{err}")
  }
  // Identical => 10000 bps (100%)
  assert_eq(e1.jaccard_similarity_bps(e1, s, e), 10000)
  // {9, 12} vs {9, 15}: intersection=1 ({9}), union=3 ({9,12,15}) => 3333 bps
  assert_eq(e1.jaccard_similarity_bps(e2, s, e), 3333)
}
