///|
test "from_natural parses English phrases" {
  let cases = [
    ("every minute", "* * * * *"),
    ("every 5 minutes", "*/5 * * * *"),
    ("every 2 hours", "0 */2 * * *"),
    ("every 10 seconds", "*/10 * * * * *"),
    ("every day at 09:30", "30 9 * * *"),
    ("every weekday at 09:00", "0 9 * * 1-5"),
    ("every monday at 10:15", "15 10 * * 1"),
    ("last day of month at 23:00", "0 23 L * *"),
  ]
  for item in cases {
    let (phrase, expected) = item
    match @cronexpr.from_natural(phrase) {
      Ok(expr) => assert_eq(expr.to_canonical_string(), expected)
      Err(e) => fail("failed to parse '\{phrase}': \{e}")
    }
  }
}

///|
test "from_natural parses Chinese phrases and rejects unknown input" {
  let cases = [
    ("每分钟", "* * * * *"),
    ("每 5 分钟", "*/5 * * * *"),
    ("每 2 小时", "0 */2 * * *"),
    ("每天 09:30", "30 9 * * *"),
    ("每工作日 09:00", "0 9 * * 1-5"),
    ("每周一 10:00", "0 10 * * 1"),
    ("每月最后一天 23:00", "0 23 L * *"),
  ]
  for item in cases {
    let (phrase, expected) = item
    match @cronexpr.from_natural(phrase) {
      Ok(expr) => assert_eq(expr.to_canonical_string(), expected)
      Err(e) => fail("failed to parse '\{phrase}': \{e}")
    }
  }
  assert_true(@cronexpr.from_natural("whenever I feel like it") is Err(_))
}
