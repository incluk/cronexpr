///|
test "parse_crontab extracts env vars, entries, comments, and errors" {
  let raw =
    #|SHELL=/bin/bash
    #|MAILTO=ops@example.com
    #|
    #|# Nightly DB Backup
    #|0 2 * * * /usr/local/bin/backup.sh --full
    #|# Weekly Cleanup
    #|@weekly /usr/local/bin/cleanup.sh
    #|bad_line_here
    #|99 * * * * /usr/local/bin/broken.sh
  let cf = @cronexpr.parse_crontab(raw)
  assert_eq(cf.env_vars.length(), 2)
  assert_eq(cf.env_vars[0], ("SHELL", "/bin/bash"))
  assert_eq(cf.entries.length(), 2)
  assert_eq(cf.entries[0].comment, "Nightly DB Backup")
  assert_eq(cf.entries[0].command, "/usr/local/bin/backup.sh --full")
  assert_eq(cf.entries[1].schedule.to_canonical_string(), "0 0 * * 0")
  assert_eq(cf.errors.length(), 2)
  let sched = cf.to_scheduler()
  assert_eq(sched.job_count(), 2)
  assert_true(cf.format().contains("SHELL=/bin/bash"))
  assert_true(cf.format().contains("0 2 * * * /usr/local/bin/backup.sh --full"))
}
