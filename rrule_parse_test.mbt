///|
test "parse_rrule bidirectional roundtrip with to_rrule" {
  let samples = [
    "0 9 * * 1-5", "*/15 * * * *", "0 23 L * *", "0 12 L-2 * *", "0 10 ? * MON#2",
    "0 17 ? * FRIL", "0 0 1 1,4,7,10 *",
  ]
  for raw in samples {
    let orig = match @cronexpr.parse(raw) {
      Ok(e) => e
      Err(err) => fail("\{err}")
    }
    let rr = match orig.to_rrule() {
      Ok(s) => s
      Err(err) => fail("\{err}")
    }
    let back = match @cronexpr.parse_rrule("RRULE:" + rr) {
      Ok(e) => e
      Err(err) => fail("parse_rrule failed for '\{rr}': \{err}")
    }
    assert_true(orig.equivalent(back))
  }
}

///|
test "parse_rrule handles INTERVAL and rejects unsupported keys" {
  match @cronexpr.parse_rrule("FREQ=MINUTELY;INTERVAL=10") {
    Ok(e) => assert_eq(e.to_canonical_string(), "*/10 * * * *")
    Err(err) => fail("\{err}")
  }
  match @cronexpr.parse_rrule("FREQ=SECONDLY;INTERVAL=15") {
    Ok(e) => assert_eq(e.to_canonical_string(), "*/15 * * * * *")
    Err(err) => fail("\{err}")
  }
  assert_true(@cronexpr.parse_rrule("FREQ=WEEKLY;INTERVAL=2") is Err(_))
  assert_true(@cronexpr.parse_rrule("FREQ=DAILY;COUNT=5") is Err(_))
}
