///|
test "render_cron_template substitutes placeholders and rejects unresolved vars" {
  let res = @cronexpr.render_cron_template("{{min}} {{hr}} * * {{days}}", [
    ("min", "30"),
    ("hr", "9"),
    ("days", "MON-FRI"),
  ])
  match res {
    Ok(expr) => assert_eq(expr.to_canonical_string(), "30 9 * * 1-5")
    Err(e) => fail("\{e}")
  }
  let missing = @cronexpr.render_cron_template("{{min}} {{hr}} * * *", [
    ("min", "0"),
  ])
  assert_true(missing is Err(_))
}
