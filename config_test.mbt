///|
test "parse_job_config loads INI/TOML job sections and converts to Scheduler" {
  let doc =
    #|# Production schedules
    #|[db-backup]
    #|cron = "0 2 * * *"
    #|enabled = true
    #|timezone = "+08:00"
    #|command = "/opt/backup.sh"
    #|
    #|[weekly-digest]
    #|schedule = "@weekly"
    #|enabled = false
    #|
    #|[broken-job]
    #|cron = "99 * * * *"
  let cfg = @cronexpr.parse_job_config(doc)
  assert_eq(cfg.jobs.length(), 2)
  assert_eq(cfg.errors.length(), 1)
  assert_eq(cfg.jobs[0].name, "db-backup")
  assert_eq(cfg.jobs[0].timezone.format(), "+08:00")
  assert_eq(cfg.jobs[0].command, "/opt/backup.sh")
  assert_false(cfg.jobs[1].enabled)
  let sched = cfg.to_scheduler()
  assert_eq(sched.job_count(), 2)
}
