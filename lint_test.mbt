///|
test "lint detects impossible date E001" {
  let expr = match @cronexpr.parse("0 0 30 2 *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let diags = expr.lint()
  assert_true(diags.iter().any(fn(d) { d.code == "E001" }))
  assert_true(expr.has_warnings())
  assert_true(expr.health_score() <= 40)
}

///|
test "lint detects DOM+DOW union pitfall W002 and high frequency W001" {
  let union_expr = match @cronexpr.parse("0 9 15 * 1") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(union_expr.lint().iter().any(fn(d) { d.code == "W002" }))
  let fast_expr = match @cronexpr.parse("*/5 * * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(fast_expr.lint().iter().any(fn(d) { d.code == "W001" }))
}

///|
test "lint detects leap day W003 and macro suggestion I001" {
  let leap = match @cronexpr.parse("0 0 29 2 *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(leap.lint().iter().any(fn(d) { d.code == "W003" }))
  let daily = match @cronexpr.parse("0 0 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(daily.suggest_macro(), Some("@daily"))
  assert_true(daily.lint().iter().any(fn(d) { d.code == "I001" }))
  // Clean canonical expression with no pitfalls scores 100
  let clean = match @cronexpr.parse("30 9 * * 1-5") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_false(clean.has_warnings())
  assert_eq(clean.health_score(), 100)
}
