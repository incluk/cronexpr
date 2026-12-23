///|
test "DateTime and ZonedDateTime ISO-8601 parsing" {
  match @cronexpr.DateTime::parse_iso8601("2026-12-23T21:30:45") {
    Ok(dt) => assert_eq(dt.format(), "2026-12-23 21:30:45")
    Err(e) => fail("\{e}")
  }
  match @cronexpr.DateTime::parse_iso8601("2026-12-23") {
    Ok(dt) => assert_eq(dt.format(), "2026-12-23 00:00:00")
    Err(e) => fail("\{e}")
  }
  match @cronexpr.ZonedDateTime::parse_iso8601("2026-12-23T21:30:00+08:00") {
    Ok(zdt) => {
      assert_eq(zdt.format(), "2026-12-23T21:30:00+08:00")
      match zdt.to_utc() {
        Ok(u) => assert_eq(u.format(), "2026-12-23 13:30:00")
        Err(e) => fail("\{e}")
      }
    }
    Err(e) => fail("\{e}")
  }
  assert_true(@cronexpr.DateTime::parse_iso8601("bad-date") is Err(_))
  assert_true(
    @cronexpr.ZonedDateTime::parse_iso8601("2026-12-23T21:30:00") is Err(_),
  )
}
