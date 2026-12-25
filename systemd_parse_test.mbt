///|
test "parse_systemd_on_calendar bidirectional roundtrip with to_systemd_on_calendar" {
  let samples = [
    "0 9 * * 1-5", "*/15 * * * *", "30 8,20 1,15 * *", "0 0 1 1,4,7,10 *", "*/20 * * * * *",
    "0 0 12 1 1 ? 2028-2030",
  ]
  for raw in samples {
    let orig = match @cronexpr.parse(raw) {
      Ok(e) => e
      Err(err) => fail("\{err}")
    }
    let sys = match orig.to_systemd_on_calendar() {
      Ok(s) => s
      Err(err) => fail("\{err}")
    }
    let back = match @cronexpr.parse_systemd_on_calendar("OnCalendar=" + sys) {
      Ok(e) => e
      Err(err) => fail("parse_systemd_on_calendar failed for '\{sys}': \{err}")
    }
    assert_true(orig.equivalent(back))
  }
  match @cronexpr.parse_systemd_on_calendar("quarterly") {
    Ok(e) => assert_eq(e.to_canonical_string(), "0 0 1 */3 *")
    Err(err) => fail("\{err}")
  }
}
