///|
test "inspect_schedule_json and audit_crontab_json return rich valid JSON payloads" {
  let j1 = @cronexpr.inspect_schedule_json(
    "0 9 * * MON-FRI",
    "2026-12-24T08:00:00",
    tz_str="Asia/Shanghai",
  )
  assert_true(j1.contains("\"ok\":true"))
  assert_true(j1.contains("\"ast_sexpr\":\"(cron "))
  assert_true(j1.contains("\"detected_format\":\"Standard5\""))
  assert_true(j1.contains("\"aws_eventbridge\":\"cron(0 9 ? * 2-6 *)\""))
  assert_true(j1.contains("\"systemd_timer\":\"Mon..Fri *-*-* 09:00:00\""))

  // Verify IANA DST America/New_York Spring-Forward transition in JSON API
  let j_ny = @cronexpr.inspect_schedule_json(
    "30 2 * * *",
    "2027-03-13T12:00:00",
    tz_str="America/New_York",
  )
  assert_true(j_ny.contains("2027-03-15T02:30:00-04:00"))

  let j_err = @cronexpr.inspect_schedule_json("bad expr", "2026-12-24T08:00:00")
  assert_true(j_err.contains("\"ok\":false"))

  let cron_doc =
    #|# DB Backup
    #|0 2 * * * /opt/backup.sh
    #|# Log Rotate
    #|0 */2 * * * /opt/rotate.sh
    #|# Duplicate Backup
    #|0 0 2 * * * /opt/backup2.sh
  let j2 = @cronexpr.audit_crontab_json(cron_doc, "2026-12-24T00:00:00")
  assert_true(j2.contains("\"ok\":true"))
  assert_true(j2.contains("\"job_count\":3"))
  assert_true(j2.contains("DB Backup"))
}
