///|
test "stress: 1000 consecutive triggers across multi-year leap boundaries" {
  let expr = match @cronexpr.parse("30 8 * * MON-FRI") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let start = match @cronexpr.DateTime::new(2026, 1, 1, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let runs = expr.next_n(start, 1000)
  assert_eq(runs.length(), 1000)
  // Verify strict monotonicity and that every timestamp matches
  for i = 0; i < runs.length(); i = i + 1 {
    assert_true(expr.matches(runs[i]))
    if i > 0 {
      assert_true(runs[i] > runs[i - 1])
    }
  }
  // 1000 weekdays spans nearly 4 years (crosses 2028 leap year!)
  assert_true(runs[999].year >= 2029)
}

///|
test "stress: bidirectional AWS EventBridge conversion roundtrip" {
  let samples = [
    "0 9 * * 1-5", "30 14 ? * 0", "0 10 ? * MON#2", "0 17 ? * FRIL", "0 23 L * *",
  ]
  for raw in samples {
    let orig = match @cronexpr.parse(raw) {
      Ok(e) => e
      Err(e) => fail("\{e}")
    }
    let aws_str = match orig.to_dialect(@cronexpr.AwsEventBridge) {
      Ok(s) => s
      Err(e) => fail("to_dialect failed for '\{raw}': \{e}")
    }
    let back = match @cronexpr.parse_aws_eventbridge(aws_str) {
      Ok(e) => e
      Err(e) => fail("parse_aws_eventbridge failed for '\{aws_str}': \{e}")
    }
    assert_true(orig.equivalent(back))
  }
}
