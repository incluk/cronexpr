///|
/// Entry point for the `cronexpr` CLI and 44-scenario showcase.
/// - `moon run cmd/main` (or `moon run cmd/main -- demo`) runs the 44-scenario showcase.
/// - `moon run cmd/main -- <command> [args...]` runs CLI subcommands (`help`, `parse`,
///   `auto`, `next`, `prev`, `lint`, `diff`, `natural`, `dialect`, `explain`, `calendar`, `rrule`, `json`).
fn main {
  let raw_args = @env.args()
  if raw_args.length() > 1 && raw_args[1] != "demo" && raw_args[1] != "--demo" {
    let sub_args : Array[String] = []
    for i = 1; i < raw_args.length(); i = i + 1 {
      sub_args.push(raw_args[i])
    }
    let (code, out) = @cronexpr.run_cli(sub_args)
    println(out)
    if code != 0 {
      @env.exit(code)
    }
    return
  }
  run_showcase()
}

///|
fn run_showcase() -> Unit {
  let now = match @cronexpr.DateTime::parse_iso8601("2026-12-23T21:30:00") {
    Ok(dt) => dt
    Err(e) => {
      println("Error: \{e}")
      return
    }
  }
  println(
    "====================================================================",
  )
  println("  incluk/cronexpr — Full-Featured MoonBit Cron & Calendar Engine")
  println("  Base Time: \{now}")
  println(
    "====================================================================\n",
  )

  // 1. Standard, 7-Field Quartz & Bilingual Descriptions
  println("[1] Standard & 7-Field Quartz Expressions + Bilingual Descriptions")
  let samples = [
    ("Weekday Standup", "0 9 * * MON-FRI"),
    ("Month-End Settlement", "0 23 L * *"),
    ("Payroll (Nearest Weekday)", "0 10 15W * *"),
    ("Last Friday Release", "0 17 ? * FRIL"),
    ("2nd Monday Audit", "0 10 ? * MON#2"),
    ("7-Field Quartz (2028-2030)", "0 0 12 1 1 ? 2028-2030"),
  ]
  for item in samples {
    let (name, raw) = item
    match @cronexpr.parse(raw) {
      Ok(expr) => {
        println(
          "  * \{name}: `\{raw}` (canonical: `\{expr.to_canonical_string()}`)",
        )
        println("    ZH: \{expr.describe_zh()}")
        println("    EN: \{expr.describe_en()}")
        match expr.next(now) {
          Some(dt) => println("    Next: \{dt}")
          None => println("    Next: <none>")
        }
      }
      Err(e) => println("  * \{name}: error -> \{e}")
    }
  }

  // 2. Static Cron Linter & Health Score
  println("\n[2] Static Cron Linter & Health Score")
  let lint_targets = ["30 9 * * 1-5", "0 0 * * *", "0 9 15 * 1", "0 0 30 2 *"]
  for raw in lint_targets {
    match @cronexpr.parse(raw) {
      Ok(expr) => {
        println("  `\{raw}` -> health_score=\{expr.health_score()}/100")
        for d in expr.lint() {
          println("    \{d}")
        }
      }
      Err(_) => ()
    }
  }

  // 3. Holiday Calendar & Business-Day Scheduling
  println("\n[3] Holiday Calendar (CN Fixed) & Business-Day Policies")
  let cn_cal = @cronexpr.HolidayCalendar::cn_fixed()
  match @cronexpr.parse("0 9 1 * *") {
    Ok(expr) => {
      match expr.next_with_calendar(now, cn_cal, @cronexpr.Skip) {
        Some(dt) => println("  Skip policy            : \{dt}")
        None => ()
      }
      match expr.next_with_calendar(now, cn_cal, @cronexpr.NextBusinessDay) {
        Some(dt) => println("  NextBusinessDay policy : \{dt}")
        None => ()
      }
      match expr.next_with_calendar(now, cn_cal, @cronexpr.PrevBusinessDay) {
        Some(dt) => println("  PrevBusinessDay policy : \{dt}")
        None => ()
      }
    }
    Err(_) => ()
  }

  // 4. Cross-Timezone Scheduling (ISO-8601)
  println("\n[4] Cross-Timezone Scheduling (CST -> UTC / EST / JST)")
  match @cronexpr.ZonedDateTime::parse_iso8601("2026-12-23T21:30:00+08:00") {
    Ok(now_cst) =>
      match @cronexpr.parse("0 9 * * MON-FRI") {
        Ok(expr) =>
          match expr.next_in_tz(now_cst) {
            Some(next_cst) => {
              println("  Beijing (CST): \{next_cst}")
              match next_cst.with_tz(@cronexpr.TimeZone::utc()) {
                Ok(z) => println("  UTC          : \{z}")
                Err(_) => ()
              }
              match @cronexpr.TimeZone::parse("EST") {
                Ok(est) =>
                  match next_cst.with_tz(est) {
                    Ok(z) => println("  New York(EST): \{z}")
                    Err(_) => ()
                  }
                Err(_) => ()
              }
            }
            None => ()
          }
        Err(_) => ()
      }
    Err(_) => ()
  }

  // 5. Multi-Job Scheduler, Conflict Detection & Deterministic Jitter
  println(
    "\n[5] Multi-Job Scheduler, Conflict Detection & Jitter De-confliction",
  )
  let sched = @cronexpr.Scheduler::new()
  let _ = sched.add_job("db-backup", "0 2 * * *")
  let _ = sched.add_job("log-rotate", "0 */2 * * *")
  let _ = sched.add_job("cache-warmup", "*/30 * * * *")
  let win_start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(_) => now
  }
  let win_end = match @cronexpr.DateTime::new(2026, 12, 24, 4, 0) {
    Ok(d) => d
    Err(_) => now
  }
  let conflicts = sched.detect_conflicts(win_start, win_end)
  println("  Detected \{conflicts.length()} collisions in [00:00, 04:00]:")
  for c in conflicts {
    println("    ! \{c}")
  }
  let spread = sched.jittered_timeline(win_start, win_end, 180, limit=5)
  println("  First 5 jittered events (max 180s spread):")
  for ev in spread {
    println("    ~ \{ev}")
  }

  // 6. Load Analytics & 24h ASCII Distribution Chart
  println("\n[6] Load Analytics & 24-Hour ASCII Distribution")
  match @cronexpr.business_hours_every(20) {
    Ok(expr) => {
      let day_end = match
        @cronexpr.DateTime::new(2026, 12, 24, 23, 59, second=59) {
        Ok(d) => d
        Err(_) => now
      }
      let stats = expr.analyze_window(win_start, day_end)
      println(
        "  Runs on 2026-12-24: \{stats.total_runs}, avg gap: \{@cronexpr.format_duration_en(stats.avg_gap_seconds)}",
      )
      println(
        "  Estimated yearly runs (2027): \{expr.estimate_yearly_runs(2027)}",
      )
      println(stats.render_hourly_chart())
    }
    Err(_) => ()
  }

  // 7. CronDiff & Trigger Delta
  println("\n[7] CronDiff & Trigger Delta (Config Migration Audit)")
  match (@cronexpr.parse("0 9,12 * * *"), @cronexpr.parse("0 9,15 * * *")) {
    (Ok(old_e), Ok(new_e)) => {
      let diff = old_e.diff(new_e)
      println("  ZH: \{diff.summary_zh()}")
      println("  EN: \{diff.summary_en()}")
    }
    _ => ()
  }

  // 8. Unix Crontab File Parser & Auditor
  println("\n[8] Unix Crontab File Parser & Auditor")
  let crontab_text =
    #|SHELL=/bin/bash
    #|# Nightly backup
    #|0 2 * * * /opt/scripts/backup.sh
    #|# Weekly digest
    #|@weekly /opt/scripts/digest.sh
  let cf = @cronexpr.parse_crontab(crontab_text)
  println(
    "  Parsed \{cf.entries.length()} jobs, \{cf.env_vars.length()} env vars, \{cf.errors.length()} errors",
  )

  // 9. Bilingual Natural Language Parser
  println("\n[9] Bilingual Natural Language -> Cron Parser")
  for
    phrase in [
      "every weekday at 09:00", "每 15 分钟", "每月最后一天 23:00",
    ] {
    match @cronexpr.from_natural(phrase) {
      Ok(expr) => println("  '\{phrase}' => `\{expr.to_canonical_string()}`")
      Err(e) => println("  '\{phrase}' => error: \{e}")
    }
  }

  // 10. Maintenance Blackout Window Filtering
  println("\n[10] Maintenance Blackout Window Filtering")
  match
    (
      @cronexpr.DateTime::new(2026, 12, 24, 2, 0),
      @cronexpr.DateTime::new(2026, 12, 24, 4, 0),
      @cronexpr.parse("0 * * * *"),
    ) {
    (Ok(fs), Ok(fe), Ok(hourly)) =>
      match @cronexpr.TimeWindow::new("DB Upgrade Freeze", fs, fe) {
        Ok(win) => {
          let safe_runs = hourly.next_n_outside_blackouts(win_start, 4, [win])
          println("  Hourly runs skipping [02:00..04:00] freeze:")
          for dt in safe_runs {
            println("    + \{dt}")
          }
        }
        Err(_) => ()
      }
    _ => ()
  }

  // 11. Fluent CronBuilder & Countdown
  println("\n[11] Fluent CronBuilder & Bilingual Countdown")
  let built = @cronexpr.CronBuilder::new()
    .at_time(23, 55)
    .on_last_weekday_of_month()
  match built.build() {
    Ok(expr) => {
      println("  Built: `\{built.to_cron_string()}`")
      match (expr.countdown_zh(now), expr.countdown_en(now)) {
        (Some(zh), Some(en)) => println("  Countdown: \{zh} / \{en}")
        _ => ()
      }
    }
    Err(_) => ()
  }

  // 12. Zero-Dependency JSON Export
  println("\n[12] Zero-Dependency JSON Export (API / Wasm Interop)")
  match @cronexpr.parse("0 9 * * 1-5") {
    Ok(expr) => println("  \{expr.to_json()}")
    Err(_) => ()
  }

  // 13. Outage Misfire Recovery
  println("\n[13] Outage Misfire Recovery (`FireOnceNow` vs `FireAllMissed`)")
  match
    (
      @cronexpr.parse("0 * * * *"),
      @cronexpr.DateTime::new(2026, 12, 24, 1, 0),
      @cronexpr.DateTime::new(2026, 12, 24, 4, 15),
    ) {
    (Ok(hourly), Ok(last_run), Ok(recovered_at)) => {
      let rep = hourly.recover_misfires(
        last_run,
        recovered_at,
        @cronexpr.FireOnceNow,
      )
      println(
        "  Downtime \{last_run} -> \{recovered_at}: missed=\{rep.missed_triggers.length()}, actions=\{rep.action_triggers.length()}, skipped=\{rep.skipped_count}",
      )
    }
    _ => ()
  }

  // 14. Cross-Platform Dialect, Systemd OnCalendar & K8s CronJob YAML
  println("\n[14] Cross-Platform Dialect, Systemd OnCalendar & K8s CronJob")
  match @cronexpr.parse("30 9 * * MON-FRI") {
    Ok(expr) => {
      match expr.to_dialect(@cronexpr.AwsEventBridge) {
        Ok(s) => println("  AWS EventBridge : \{s}")
        Err(_) => ()
      }
      match expr.to_dialect(@cronexpr.Quartz7) {
        Ok(s) => println("  Quartz 7-field  : \{s}")
        Err(_) => ()
      }
      match expr.to_systemd_on_calendar() {
        Ok(s) => println("  systemd timer   : OnCalendar=\{s}")
        Err(_) => ()
      }
    }
    Err(_) => ()
  }

  // 15. Built-in CLI Dispatcher
  println("\n[15] Built-in CLI Dispatcher (`run_cli`)")
  let (_, cli_out) = @cronexpr.run_cli(["dialect", "aws", "0 10 ? * MON#2"])
  println("  $ cronexpr dialect aws '0 10 ? * MON#2' => \{cli_out}")

  // 16. RFC 5545 RRULE & .ics Export
  println("\n[16] RFC 5545 RRULE & iCalendar (.ics) Export")
  match @cronexpr.parse("0 9 * * 1-5") {
    Ok(expr) =>
      match expr.to_rrule() {
        Ok(rr) => println("  RRULE: \{rr}")
        Err(_) => ()
      }
    Err(_) => ()
  }

  // 17. Job Execution Overlap & Concurrency Guard
  println("\n[17] Job Execution Overlap & Peak Concurrency Guard")
  match @cronexpr.parse("*/5 * * * *") {
    Ok(expr) => {
      let rep = expr.check_execution_overlap(win_start, win_end, 720L)
      println(
        "  `*/5 * * * *` with 12m runtime: overlap=\{rep.will_overlap}, max_concurrency=\{rep.max_concurrency}, safe_max=\{rep.safe_max_duration_seconds}s",
      )
    }
    Err(_) => ()
  }

  // 18. CompositeSchedule Set Algebra (Difference)
  println("\n[18] CompositeSchedule Set Algebra (Work Hours EXCEPT Lunch)")
  match (@cronexpr.parse("0 9-17 * * *"), @cronexpr.parse("0 12-13 * * *")) {
    (Ok(work), Ok(lunch)) => {
      let sched_diff = @cronexpr.CompositeSchedule::difference(
        @cronexpr.CompositeSchedule::single(work),
        @cronexpr.CompositeSchedule::single(lunch),
      )
      match @cronexpr.DateTime::new(2026, 12, 24, 11, 0) {
        Ok(t11) =>
          match sched_diff.next(t11) {
            Some(dt) =>
              println("  Next after 11:00 skipping 12:00-13:00: \{dt}")
            None => ()
          }
        Err(_) => ()
      }
    }
    _ => ()
  }

  // 19. Rate-Limit / Quota Budget Guardrail
  println("\n[19] Rate-Limit / Quota Budget Guardrail")
  let policy = @cronexpr.QuotaPolicy::new(
    max_per_hour=Some(4),
    max_per_day=Some(48),
    min_interval_seconds=Some(600L),
  )
  match @cronexpr.parse("*/5 * * * *") {
    Ok(expr) => {
      let q = expr.check_quota(win_start, win_end, policy)
      println(
        "  `*/5 * * * *` allowed=\{q.allowed}, violations=\{q.violations.length()}",
      )
    }
    Err(_) => ()
  }

  // 20. ASCII Monthly Calendar Visualizer
  println("\n[20] ASCII Monthly Calendar Grid (`0 9 * * MON-FRI` in 2027-01)")
  match @cronexpr.parse("0 9 * * MON-FRI") {
    Ok(expr) => println(expr.render_month_calendar(2027, 1))
    Err(_) => ()
  }

  // 21. Jenkins-Style Hashed Cron (`H`) Expansion
  println("[21] Jenkins-Style Hashed Cron (`H/15 H(1-4) * * 1-5`)")
  for svc in ["svc-payments", "svc-search", "svc-billing"] {
    match @cronexpr.expand_hashed_cron("H/15 H(1-4) * * 1-5", svc) {
      Ok(e) => println("  \{svc} => `\{e.to_canonical_string()}`")
      Err(err) => println("  \{svc} => error: \{err}")
    }
  }

  // 22. ETL ScheduleDag Dependency Ordering Audit
  println("\n[22] ETL ScheduleDag Topological Sort & Ordering Audit")
  let dag = @cronexpr.ScheduleDag::new()
  let _ = dag.add_job("extract", "0 1 * * *", duration_seconds=2400L)
  let _ = dag.add_job("transform", "30 1 * * *", duration_seconds=600L, depends_on=[
    "extract",
  ])
  let _ = dag.add_job("load", "0 2 * * *", duration_seconds=300L, depends_on=[
    "transform",
  ])
  match dag.topological_order() {
    Ok(order) => println("  Topo order: " + order.join(" -> "))
    Err(err) => println("  DAG error: \{err}")
  }
  for w in dag.audit_ordering(win_start, win_end) {
    println("  ! \{w}")
  }

  // 23. SRE SLA Delivery Simulator
  println("\n[23] SRE SLA Delivery Simulator")
  match
    (
      @cronexpr.parse("0 * * * *"),
      @cronexpr.DateTime::new(2026, 12, 24, 2, 0),
      @cronexpr.DateTime::new(2026, 12, 24, 4, 30),
      @cronexpr.DateTime::new(2026, 12, 24, 23, 59),
    ) {
    (Ok(hourly), Ok(os), Ok(oe), Ok(day_end)) =>
      match @cronexpr.TimeWindow::new("Region Outage", os, oe) {
        Ok(outage) => {
          let sla = hourly.simulate_sla(
            win_start,
            day_end,
            [outage],
            target_bps=9500,
          )
          println(
            "  Delivery: \{sla.successful_runs}/\{sla.expected_runs} (\{sla.delivery_rate_percent()}), meets_95%_target=\{sla.meets_target}",
          )
        }
        Err(_) => ()
      }
    _ => ()
  }

  // 24. Field-by-Field Explanation Table
  println("\n[24] Field-by-Field Explanation Table (`0 10 ? * MON#2`)")
  match @cronexpr.parse("0 10 ? * MON#2") {
    Ok(expr) => println(expr.explain().render_table())
    Err(_) => ()
  }

  // 25. FinOps Monthly/Yearly Cost Forecast
  println("[25] FinOps Monthly & Yearly Budget Forecast")
  let cost_model = @cronexpr.CostModel::new(
    currency="USD",
    cost_per_run_micros=1000L,
    duration_seconds=10L,
    cost_per_second_micros=500L,
  )
  match @cronexpr.parse("*/15 * * * *") {
    Ok(expr) => {
      let m_est = expr.estimate_monthly_cost(2027, 1, cost_model)
      let y_est = expr.estimate_yearly_cost(2027, cost_model)
      println("  Jan 2027: \{m_est.runs} runs => \{m_est.format_cost()}")
      println("  FY  2027: \{y_est.runs} runs => \{y_est.format_cost()}")
    }
    Err(_) => ()
  }

  // 26. Fleet Auto-Staggering Solver
  println(
    "\n[26] Fleet Auto-Staggering Solver (4 Microservices, Zero Collisions)",
  )
  for sj in @cronexpr.stagger_hourly(["api", "auth", "billing", "search"]) {
    println("  \{sj.name} => `\{sj.expr.to_canonical_string()}`")
  }

  // 27. 7x24 Weekly Execution Intensity Heatmap
  println("\n[27] 7x24 Weekly Execution Intensity Heatmap")
  match
    (
      @cronexpr.parse("*/15 9-11 * * MON-FRI"),
      @cronexpr.Date::new(2026, 12, 21),
    ) {
    (Ok(expr), Ok(start_d)) => println(expr.render_weekly_heatmap(start_d))
    _ => ()
  }

  // 28. Top Noisiest Jobs Ranking
  println("[28] Scheduler Frequency Ranking (Hottest -> Coldest)")
  match @cronexpr.DateTime::new(2026, 12, 24, 23, 59, second=59) {
    Ok(day_end) =>
      for r in sched.rank_by_frequency(win_start, day_end) {
        println(
          "  # \{r.name}: \{r.runs_in_window} runs/day (health=\{r.health_score}/100)",
        )
      }
    Err(_) => ()
  }

  // 29. INI/TOML Multi-Job Config Loader
  println("\n[29] INI/TOML Multi-Job Config Loader")
  let cfg_doc =
    #|[db-backup]
    #|cron = "0 2 * * *"
    #|timezone = "+08:00"
    #|command = "/opt/backup.sh"
  let parsed_cfg = @cronexpr.parse_job_config(cfg_doc)
  println(
    "  Loaded \{parsed_cfg.jobs.length()} job(s), \{parsed_cfg.errors.length()} error(s)",
  )

  // 30. Audit Log Timeline Exporters (CSV / Markdown / NDJSON)
  println("\n[30] Timeline Audit Exporters (Markdown Preview)")
  let sample_events = sched.timeline(win_start, win_end, limit=3)
  println(@cronexpr.export_timeline_markdown(sample_events))

  // 31. Multi-Tenant Operational Risk Classifier
  println("[31] Multi-Tenant Risk Assessment")
  for raw in ["@daily", "0 * * * *", "*/5 * * * *", "*/10 * * * * *"] {
    match @cronexpr.parse(raw) {
      Ok(expr) => {
        let ra = expr.assess_risk()
        println(
          "  `\{raw}` => tier=\{ra.tier}, yearly_runs=\{ra.estimated_yearly_runs}, health=\{ra.health_score}/100",
        )
      }
      Err(_) => ()
    }
  }

  // 32. Global Cross-Timezone Working-Hours Standup Finder
  println("\n[32] Global Working-Hours Standup Finder (UTC + CET + CST)")
  match
    (@cronexpr.TimeZone::parse("+01:00"), @cronexpr.TimeZone::parse("+08:00")) {
    (Ok(cet), Ok(cst)) =>
      match
        @cronexpr.suggest_global_standup_cron([
          @cronexpr.TimeZone::utc(),
          cet,
          cst,
        ]) {
        Ok(standup) =>
          println(
            "  Suggested UTC standup Cron: `\{standup.to_canonical_string()}` (\{standup.describe_en()})",
          )
        Err(err) => println("  Error: \{err}")
      }
    _ => ()
  }

  // 33. Parameterized Cron Template Renderer
  println("\n[33] Parameterized Cron Template Renderer")
  match
    @cronexpr.render_cron_template("{{min}} {{hr}} * * {{days}}", [
      ("min", "30"),
      ("hr", "9"),
      ("days", "MON-FRI"),
    ]) {
    Ok(expr) => println("  Rendered => `\{expr.to_canonical_string()}`")
    Err(err) => println("  Template error: \{err}")
  }

  // 34. Universal Auto-Parser (AWS EventBridge / Jenkins H / Natural)
  println("\n[34] Universal Auto-Parser (`parse_auto`)")
  for raw in ["cron(30 9 ? * 2-6 *)", "H/15 * * * *", "每工作日 09:00"] {
    match @cronexpr.parse_auto(raw, seed_key="demo") {
      Ok((fmt, expr)) =>
        println("  '\{raw}' -> [\{fmt}] `\{expr.to_canonical_string()}`")
      Err(err) => println("  '\{raw}' -> error: \{err}")
    }
  }

  // 35. SRE Idle-Window / Safe Maintenance Slot Finder
  println("\n[35] SRE Longest Idle Maintenance Slot Finder")
  match @cronexpr.DateTime::new(2026, 12, 24, 23, 59) {
    Ok(day_end) =>
      match sched.longest_idle_window(win_start, day_end) {
        Some(slot) => println("  Safest maintenance slot: \{slot}")
        None => ()
      }
    Err(_) => ()
  }

  // 36. Legacy Crontab -> Kubernetes CronJob Batch Migration
  println("\n[36] Crontab -> Kubernetes CronJob Batch Migrator")
  let (k8s_yamls, mig_warns) = @cronexpr.migrate_crontab_to_k8s(
    crontab_text, "alpine:3.20",
  )
  println(
    "  Generated \{k8s_yamls.length()} K8s CronJob manifest(s), \{mig_warns.length()} warning(s)",
  )

  // 37. Expression Optimizer & Simplifier
  println("\n[37] Expression Optimizer & Simplifier")
  match @cronexpr.parse("0 0,15,30,45 9,10,11 * * MON,TUE,WED,THU,FRI") {
    Ok(expr) => {
      let opt = expr.optimize()
      println("  `\{opt.original}` => `\{opt.optimized}`")
    }
    Err(_) => ()
  }

  // 38. DST Transition-Hour Safety Auditor
  println("\n[38] DST Transition-Hour Safety Auditor")
  match @cronexpr.parse("30 2 * * *") {
    Ok(expr) => {
      let dst = expr.check_dst_safety()
      println("  `30 2 * * *` => \{dst.risk}: \{dst.recommendation}")
    }
    Err(_) => ()
  }

  // 39. Semantic Duplicate Schedule Detection
  println("\n[39] Semantic Duplicate Schedule Detection")
  let dup_sched = @cronexpr.Scheduler::new()
  let _ = dup_sched.add_job("job-a", "@daily")
  let _ = dup_sched.add_job("job-b", "0 0 * * *")
  let _ = dup_sched.add_job("job-c", "0 0 0 * * *")
  for g in dup_sched.find_duplicate_schedules() {
    let names = g.job_names.join(", ")
    println("  Duplicate group `\{g.canonical}`: \{names}")
  }

  // 40. Jaccard Trigger Similarity
  println(
    "\n[40] Jaccard Trigger Similarity (`0 9,12 * * *` vs `0 9,15 * * *`)",
  )
  match
    (
      @cronexpr.parse("0 9,12 * * *"),
      @cronexpr.parse("0 9,15 * * *"),
      @cronexpr.DateTime::new(2026, 12, 24, 23, 59),
    ) {
    (Ok(e1), Ok(e2), Ok(day_end)) => {
      let sim = e1.jaccard_similarity_bps(e2, win_start, day_end)
      println("  Similarity: \{sim}/10000 bps")
    }
    _ => ()
  }

  // 41. Bidirectional RFC 5545 RRULE & systemd OnCalendar Parsing
  println("\n[41] Bidirectional RFC 5545 RRULE & systemd OnCalendar Parsing")
  for
    spec in [
      "RRULE:FREQ=WEEKLY;BYDAY=MO,WE,FR;BYHOUR=9;BYMINUTE=30", "OnCalendar=Mon..Fri *-*-* 09:00:00",
    ] {
    match @cronexpr.parse_auto(spec) {
      Ok((fmt, expr)) =>
        println("  [\{fmt}] '\{spec}' => `\{expr.to_canonical_string()}`")
      Err(err) => println("  error: \{err}")
    }
  }

  // 42. Chinese Weekend Makeup Workdays (调休补班) & US Federal Floating Holidays
  println(
    "\n[42] Chinese Makeup Workdays (调休补班) & US Federal Floating Holidays",
  )
  match (@cronexpr.Date::new(2026, 10, 10), @cronexpr.Date::new(2026, 11, 26)) {
    (Ok(makeup_sat), Ok(thanksgiving)) => {
      let cn = @cronexpr.HolidayCalendar::cn_fixed().add_makeup_workday(
        makeup_sat,
      )
      let us = @cronexpr.HolidayCalendar::us_federal()
      println(
        "  2026-10-10 (Sat makeup workday) is_business_day=\{cn.is_business_day(makeup_sat)}",
      )
      println(
        "  2026-11-26 (US 4th Thu Nov Thanksgiving) is_holiday=\{us.is_holiday(thanksgiving)}",
      )
    }
    _ => ()
  }

  // 43. Stateful CronRuntime Tick Engine, Retry Backoff & Crash-Safe Snapshot
  println("\n[43] Stateful CronRuntime Tick Engine, Retry Backoff & Snapshot")
  let rt = @cronexpr.CronRuntime::new(win_start)
  let _ = rt.register_job("sync-orders", "0 * * * *", retry_delays_seconds=[
    30, 120,
  ])
  match @cronexpr.DateTime::new(2026, 12, 24, 1, 0) {
    Ok(t1) => {
      let d1 = rt.tick(t1)
      let retry_s = match rt.report_failure("sync-orders", t1) {
        Some(d) => d.format()
        None => "none"
      }
      println(
        "  Tick @ 01:00 dispatched=\{d1.length()}, scheduled_retry=\{retry_s}",
      )
      let snap = rt.export_snapshot()
      match @cronexpr.CronRuntime::import_snapshot(snap) {
        Ok(restored) => {
          let wake_s = match restored.next_wakeup() {
            Some(d) => d.format()
            None => "none"
          }
          println("  Restored runtime next_wakeup=\{wake_s}")
        }
        Err(_) => ()
      }
    }
    Err(_) => ()
  }

  // 44. All-in-One Web Studio JSON Inspector
  println(
    "\n[44] Web Studio All-in-One Inspector API (`inspect_schedule_json`)",
  )
  let studio_json = @cronexpr.inspect_schedule_json(
    "0 10 ? * MON#2", "2026-12-24T08:00:00",
  )
  println("  JSON payload size: \{studio_json.length()} bytes")

  // 45. Compiler-Grade Formal CronAst, S-Expression & Constant Folding
  println(
    "\n[45] Compiler Formal CronAst S-Expression & Constant-Folding Optimizer",
  )
  match @cronexpr.parse_ast("0-59/1 9-12,11-15 5-5 JAN-MAR MON#2") {
    Ok(ast) => {
      let folded = ast.fold_constants()
      println("  Raw AST S-Expr: \{ast.to_sexpr()}")
      println("  Folded Cron   : \{folded.pretty_print()}")
    }
    Err(_) => ()
  }

  // 46. Zero-Dependency Rule-Based IANA DST Timezone Engine
  println(
    "\n[46] Zero-Dependency IANA DST Engine (North America & Southern Hemisphere)",
  )
  match
    (
      @cronexpr.parse("30 2 * * *"),
      @cronexpr.IanaZone::parse("America/New_York"),
      @cronexpr.IanaZone::parse("Australia/Sydney"),
      @cronexpr.DateTime::new(2027, 3, 14, 6, 0),
    ) {
    (Ok(daily_230), Ok(ny), Ok(syd), Ok(pre_gap_utc)) => {
      let skip_s = match daily_230.next_in_iana(pre_gap_utc, ny) {
        Some((_, zdt)) => zdt.format()
        None => "none"
      }
      let shift_s = match
        daily_230.next_in_iana(
          pre_gap_utc,
          ny,
          gap_policy=@cronexpr.DstGapPolicy::ShiftForward,
        ) {
        Some((_, zdt)) => zdt.format()
        None => "none"
      }
      let syd_s = match daily_230.next_in_iana(pre_gap_utc, syd) {
        Some((_, zdt)) => zdt.format()
        None => "none"
      }
      println("  US Spring-Forward SkipGap     : \{skip_s}")
      println("  US Spring-Forward ShiftForward: \{shift_s}")
      println("  Australia/Sydney Southern DST : \{syd_s}")
    }
    _ => ()
  }

  // 47. Astronomical 24 Chinese Solar Terms (二十四节气) & Qingming Statutory Holiday
  println(
    "\n[47] Astronomical 24 Chinese Solar Terms & Statutory Qingming Holiday",
  )
  match
    (
      @cronexpr.solar_term_date(2027, @cronexpr.SolarTerm::Qingming),
      @cronexpr.solar_term_date(2027, @cronexpr.SolarTerm::Dongzhi),
      @cronexpr.parse("0 9 * * *"),
      @cronexpr.DateTime::new(2027, 4, 4, 12, 0),
    ) {
    (Ok(qm), Ok(dz), Ok(daily_9), Ok(apr4_noon)) => {
      let cn_qm = @cronexpr.HolidayCalendar::cn_with_qingming(2027)
      let next_work = match
        daily_9.next_with_calendar(
          apr4_noon,
          cn_qm,
          @cronexpr.HolidayPolicy::NextBusinessDay,
        ) {
        Some(d) => d.format()
        None => "none"
      }
      println(
        "  2027 Qingming=\{qm.year}-0\{qm.month}-0\{qm.day}, Dongzhi=\{dz.year}-\{dz.month}-\{dz.day}",
      )
      println("  Next business trigger after Qingming: \{next_work}")
    }
    _ => ()
  }

  // 48. Compiler-Style DiagnosticSpan Source-Line Caret Snippet
  println("\n[48] Compiler-Style DiagnosticSpan Caret Error Rendering")
  match
    @cronexpr.parse_with_span("0 25 * * *", source_name="crontab", line=12) {
    Ok(_) => ()
    Err(span) => println(span.render_caret())
  }
}
