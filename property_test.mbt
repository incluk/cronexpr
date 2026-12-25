///|
test "property: canonical roundtrip, monotonic next, prev symmetry, and JSON invariants" {
  let corpus = [
    "* * * * *", "*/5 * * * *", "0 9 * * 1-5", "30 8,12,18 * * MON,WED,FRI", "0 0 1 1,4,7,10 *",
    "0 23 L * *", "0 18 LW * *", "0 10 15W * *", "0 17 ? * FRIL", "0 10 ? * MON#2",
    "*/20 * * * * *", "0 0 12 1 1 ? 2028-2030", "@daily", "@weekly", "@monthly",
    "@quarterly", "@business_hours", "@end_of_month",
  ]
  let base = match @cronexpr.DateTime::new(2026, 12, 24, 10, 0, second=0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  for raw in corpus {
    let expr = match @cronexpr.parse(raw) {
      Ok(e) => e
      Err(e) => fail("corpus parse failed for '\{raw}': \{e}")
    }
    // Invariant 1: Canonical roundtrip preserves semantic equivalence
    let canonical = expr.to_canonical_string()
    let reparsed = match @cronexpr.parse(canonical) {
      Ok(e) => e
      Err(e) => fail("reparse failed for canonical '\{canonical}': \{e}")
    }
    assert_true(expr.equivalent(reparsed))

    // Invariant 2: All next_n timestamps match and are strictly increasing
    let runs = expr.next_n(base, 5)
    assert_true(runs.length() > 0)
    for i = 0; i < runs.length(); i = i + 1 {
      assert_true(expr.matches(runs[i]))
      if i > 0 {
        assert_true(runs[i] > runs[i - 1])
      }
    }

    // Invariant 3: prev(runs[1]) == Some(runs[0])
    if runs.length() >= 2 {
      assert_eq(expr.prev(runs[1]), Some(runs[0]))
    }

    // Invariant 4: JSON export is a well-formed object envelope
    let j = expr.to_json()
    assert_true(j.has_prefix("{"))
    assert_true(j.has_suffix("}"))
  }
}
