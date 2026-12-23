///|
/// Runnable showcase demonstrating 7 practical real-world scenarios of `cronexpr`.
/// Run with: `moon run cmd/main`
fn main {
  let now = match @cronexpr.DateTime::new(2026, 12, 23, 21, 30, second=0) {
    Ok(dt) => dt
    Err(e) => {
      println("Error: \{e}")
      return
    }
  }
  println("==================================================================")
  println("  cronexpr — Production-Grade MoonBit Cron Engine Showcase")
  println("  Base Time: \{now}")
  println(
    "==================================================================\n",
  )

  // Scenario 1: Standard & Quartz expressions with bilingual descriptions
  println("[Scenario 1] Standard & Quartz Cron Expressions + Bilingual Docs")
  let jobs = [
    ("Weekday Standup", "0 9 * * MON-FRI"),
    ("Month-End Settlement", "0 23 L * *"),
    ("Payroll (Nearest Weekday to 15th)", "0 10 15W * *"),
    ("Last Friday Release Cut", "0 17 ? * FRIL"),
    ("2nd Monday Security Audit", "0 10 ? * MON#2"),
  ]
  for job in jobs {
    let (name, raw) = job
    match @cronexpr.parse(raw) {
      Ok(expr) => {
        println("  * \{name}: `\{raw}`")
        println("    ZH: \{expr.describe_zh()}")
        println("    EN: \{expr.describe_en()}")
        let upcoming = expr.next_n(now, 2)
        for i = 0; i < upcoming.length(); i = i + 1 {
          println("    Next #\{i + 1}: \{upcoming[i]}")
        }
      }
      Err(e) => println("  * \{name}: parse failed -> \{e}")
    }
  }

  // Scenario 2: Multi-Timezone Global Team Scheduling
  println("\n[Scenario 2] Cross-Timezone Scheduling (CST -> UTC / EST / JST)")
  let cst = match @cronexpr.TimeZone::parse("+08:00") {
    Ok(tz) => tz
    Err(_) => @cronexpr.TimeZone::utc()
  }
  let est = match @cronexpr.TimeZone::parse("EST") {
    Ok(tz) => tz
    Err(_) => @cronexpr.TimeZone::utc()
  }
  let jst = match @cronexpr.TimeZone::parse("JST") {
    Ok(tz) => tz
    Err(_) => @cronexpr.TimeZone::utc()
  }
  let now_cst = @cronexpr.ZonedDateTime::new(now, cst)
  match @cronexpr.parse("0 9 * * MON-FRI") {
    Ok(expr) =>
      match expr.next_in_tz(now_cst) {
        Some(next_cst) => {
          println("  Beijing (CST): \{next_cst}")
          match next_cst.with_tz(@cronexpr.TimeZone::utc()) {
            Ok(z) => println("  UTC          : \{z}")
            Err(_) => ()
          }
          match next_cst.with_tz(est) {
            Ok(z) => println("  New York(EST): \{z}")
            Err(_) => ()
          }
          match next_cst.with_tz(jst) {
            Ok(z) => println("  Tokyo   (JST): \{z}")
            Err(_) => ()
          }
        }
        None => ()
      }
    Err(_) => ()
  }

  // Scenario 3: Multi-Job Scheduler & Thundering-Herd Conflict Detection
  println("\n[Scenario 3] Multi-Job Scheduler & Conflict Detection")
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
  println(
    "  Detected \{conflicts.length()} timestamp collisions in [00:00, 04:00]:",
  )
  for c in conflicts {
    println("    ! \{c}")
  }

  // Scenario 4: Fluent Type-Safe CronBuilder
  println("\n[Scenario 4] Fluent Type-Safe CronBuilder")
  let built = @cronexpr.CronBuilder::new()
    .at_time(23, 55)
    .on_last_weekday_of_month()
  let raw_str = built.to_cron_string()
  match built.build() {
    Ok(expr) =>
      println(
        "  Built: `\{raw_str}` -> \{expr.describe_zh()} (\{expr.describe_en()})",
      )
    Err(e) => println("  Build error: \{e}")
  }

  // Scenario 5: SLA / Quota Window Counting & Interval Estimation
  println("\n[Scenario 5] Execution Counting & Interval Estimation")
  match @cronexpr.parse("*/15 9-17 * * MON-FRI") {
    Ok(expr) => {
      let day_start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
        Ok(d) => d
        Err(_) => now
      }
      let day_end = match
        @cronexpr.DateTime::new(2026, 12, 24, 23, 59, second=59) {
        Ok(d) => d
        Err(_) => now
      }
      let count = expr.count_between(day_start, day_end)
      println("  `*/15 9-17 * * MON-FRI` fires \{count} times on 2026-12-24")
      match expr.time_until_next(now) {
        Some(secs) =>
          println("  Seconds until next trigger from \{now}: \{secs}s")
        None => ()
      }
    }
    Err(_) => ()
  }

  // Scenario 6: 6-Field Second-Level Backfill (`prev_n`)
  println("\n[Scenario 6] 6-Field Second-Level Monitoring & Backfill")
  match @cronexpr.parse("0/20 * * * * *") {
    Ok(expr) => {
      let missed = expr.prev_n(now, 3)
      println("  Last 3 triggers before \{now}:")
      for dt in missed {
        println("    - \{dt}")
      }
    }
    Err(_) => ()
  }

  // Scenario 7: Config Validation & Structured Error Diagnostics
  println("\n[Scenario 7] Structured Config Validation Diagnostics")
  let candidates = [
    "30 8 * * 1-5", "65 * * * *", "0 18-9 * * *", "*/0 * * * *", "0 10 * * 1#6",
  ]
  for raw in candidates {
    match @cronexpr.parse(raw) {
      Ok(_) => println("  [OK]   `\{raw}`")
      Err(e) => println("  [FAIL] `\{raw}` -> \{e}")
    }
  }
}
