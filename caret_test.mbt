///|
test "parse_with_span pinpoints exact offending field columns with caret snippet" {
  match
    @cronexpr.parse_with_span("0 25 * * *", source_name="job.cron", line=3) {
    Ok(_) => fail("expected error")
    Err(span) => {
      assert_eq(span.line, 3)
      assert_eq(span.col_start, 3)
      assert_eq(span.col_end, 4)
      let rendered = span.render_caret()
      assert_true(rendered.contains("--> job.cron:3:3"))
      assert_true(rendered.contains("^~ here"))
    }
  }
}

///|
test "lint_crontab_with_carets locates line and column errors in multi-line crontab" {
  let doc =
    #|SHELL=/bin/bash
    #|# Good job
    #|0 2 * * * /opt/backup.sh
    #|0 9 35 * * /opt/bad_dom.sh
    #|@badmacro /opt/oops.sh
  let spans = @cronexpr.lint_crontab_with_carets(
    doc,
    source_name="prod.crontab",
  )
  assert_eq(spans.length(), 2)
  assert_eq(spans[0].line, 4)
  assert_eq(spans[0].col_start, 5)
  assert_eq(spans[0].col_end, 6)
  assert_true(spans[0].render_caret().contains("--> prod.crontab:4:5"))
  assert_eq(spans[1].line, 5)
  assert_eq(spans[1].col_start, 1)
}
