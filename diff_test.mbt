///|
test "CronDiff detects semantic equality and field changes" {
  let a = match @cronexpr.parse("@daily") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let b = match @cronexpr.parse("0 0 0 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let eq_diff = a.diff(b)
  assert_true(eq_diff.is_equivalent)
  assert_eq(eq_diff.changed_fields.length(), 0)

  let c = match @cronexpr.parse("30 9 * * 1-5") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let ch_diff = a.diff(c)
  assert_false(ch_diff.is_equivalent)
  assert_eq(ch_diff.changed_fields.length(), 3)
  assert_true(ch_diff.summary_en().contains("Changed 3 field(s)"))
  assert_true(ch_diff.summary_zh().contains("变更了 3 个字段"))
}

///|
test "trigger_delta computes added and removed timestamps" {
  let old_e = match @cronexpr.parse("0 9,12 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let new_e = match @cronexpr.parse("0 9,15 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 23, 59) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let (added, removed) = old_e.trigger_delta(new_e, start, end)
  assert_eq(added.length(), 1)
  assert_eq(removed.length(), 1)
  assert_eq(added[0].format(), "2026-12-24 15:00:00")
  assert_eq(removed[0].format(), "2026-12-24 12:00:00")
}
