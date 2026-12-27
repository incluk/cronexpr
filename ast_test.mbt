///|
test "parse_ast builds S-expression tree and folds overlapping intervals" {
  let ast = match
    @cronexpr.parse_ast("0-59/1 9-12,11-15,16 5-5 JAN-MAR MON#2") {
    Ok(a) => a
    Err(sp) => fail(sp.render_caret())
  }
  assert_true(ast.to_sexpr().contains("(nth-dow 1 2)"))
  let folded = ast.fold_constants()
  // 0-59/1 -> *, 9-12,11-15,16 -> 9-16, 5-5 -> 5, JAN-MAR -> 1-3, MON#2 -> 1#2
  assert_eq(folded.pretty_print(), "* 9-16 5 1-3 1#2")
  assert_eq(
    folded.to_sexpr(),
    "(cron (minute *) (hour (range 9 16)) (day_of_month 5) (month (range 1 3)) (day_of_week (nth-dow 1 2)))",
  )

  // Semantic equivalence between unoptimized and constant-folded compiled CronExpr
  let raw_compiled = match ast.compile() {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let opt_compiled = match folded.compile() {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(raw_compiled.equivalent(opt_compiled))
}

///|
test "parse_ast returns accurate DiagnosticSpan on syntax error" {
  match @cronexpr.parse_ast("0 99 * * *") {
    Ok(_) => fail("expected error")
    Err(sp) => {
      assert_eq(sp.col_start, 3)
      assert_eq(sp.col_end, 4)
    }
  }
}
