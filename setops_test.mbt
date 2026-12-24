///|
test "CompositeSchedule Union, Intersection, and Difference" {
  let e_morning = match @cronexpr.parse("0 9 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let e_evening = match @cronexpr.parse("0 18 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let base = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // Union: 09:00 OR 18:00
  let u = @cronexpr.CompositeSchedule::union_exprs([e_morning, e_evening])
  let u_runs = u.next_n(base, 2)
  assert_eq(u_runs[0].format(), "2026-12-24 09:00:00")
  assert_eq(u_runs[1].format(), "2026-12-24 18:00:00")

  // Difference: Hourly 09:00-17:00 EXCEPT 12:00-13:00 lunch break
  let work = match @cronexpr.parse("0 9-17 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let lunch = match @cronexpr.parse("0 12-13 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let diff_sched = @cronexpr.CompositeSchedule::difference(
    @cronexpr.CompositeSchedule::single(work),
    @cronexpr.CompositeSchedule::single(lunch),
  )
  let after_11 = match @cronexpr.DateTime::new(2026, 12, 24, 11, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // Skips 12:00 and 13:00, lands on 14:00
  assert_eq(
    diff_sched.next(after_11).map(fn(d) { d.format() }),
    Some("2026-12-24 14:00:00"),
  )

  // Intersection: 15th of month AND Monday (unlike Vixie OR semantics!)
  let dom15 = match @cronexpr.parse("0 9 15 * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let mon = match @cronexpr.parse("0 9 * * 1") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let both = @cronexpr.CompositeSchedule::intersection(
    @cronexpr.CompositeSchedule::single(dom15),
    @cronexpr.CompositeSchedule::single(mon),
  )
  // Next Monday the 15th after 2026-12-24 is 2027-02-15
  assert_eq(
    both.next(base).map(fn(d) { d.format() }),
    Some("2027-02-15 09:00:00"),
  )
}
