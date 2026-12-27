///|
fn result_str_to_json(res : Result[String, CronError]) -> String {
  match res {
    Ok(s) => json_escape(s)
    Err(e) => json_escape("unsupported: \{e}")
  }
}

///|
/// High-level all-in-one JSON inspector designed for Web/Wasm/JS UIs, IDE plugins,
/// and REST microservices.
///
/// Accepts any supported schedule input (`parse_auto`: 5/6/7-field Cron, `@macro`,
/// AWS EventBridge, RFC 5545 `RRULE`, Linux `systemd OnCalendar`, Jenkins `H`, or
/// EN/ZH natural language), an ISO-8601 base timestamp, a timezone string, and a seed key,
/// returning a rich JSON document with descriptions, upcoming/past triggers, lint health,
/// risk tier, DST audit, cross-platform dialect translations, monthly calendar, and 7x24 heatmap.
pub fn inspect_schedule_json(
  input : String,
  base_iso : String,
  tz_str~ : String = "+08:00",
  seed_key~ : String = "playground",
) -> String {
  let base_dt = match DateTime::parse_iso8601(base_iso) {
    Ok(d) => d
    Err(e) =>
      return "{\"ok\":false,\"error\":\{json_escape("invalid base datetime: \{e}")}}"
  }
  let (fmt, expr) = match parse_auto(input, seed_key~) {
    Ok(pair) => pair
    Err(e) => {
      let err_s = "\{e}"
      let caret = match parse_with_span(input) {
        Err(sp) => sp.render_caret()
        Ok(_) => "error: \{err_s}"
      }
      return "{\"ok\":false,\"error\":\{json_escape(err_s)},\"caret\":\{json_escape(caret)}}"
    }
  }
  let next_json_items : Array[String] = []
  match IanaZone::parse(tz_str) {
    Ok(iana) => {
      let base_utc_ts = match iana.resolve_local(base_dt) {
        Unambiguous(u, _, _) => u
        SpringForwardGap(u, _) => u
        FallBackFold(u, _, _, _) => u
      }
      let base_utc = match DateTime::from_unix_seconds(base_utc_ts) {
        Ok(d) => d
        Err(_) => base_dt
      }
      for pair in expr.next_n_in_iana(base_utc, iana, 8) {
        let (u_dt, z_dt) = pair
        let u_s = u_dt.format() + " UTC"
        next_json_items.push(
          "{\"local\":\{json_escape(z_dt.format())},\"utc\":\{json_escape(u_s)}}",
        )
      }
    }
    Err(_) => {
      let tz = match TimeZone::parse(tz_str) {
        Ok(t) => t
        Err(e) => {
          let msg = "invalid timezone: \{e}"
          return "{\"ok\":false,\"error\":\{json_escape(msg)}}"
        }
      }
      let base_zdt = ZonedDateTime::new(base_dt, tz)
      for z in expr.next_n_in_tz(base_zdt, 8) {
        let utc_s = match z.to_utc() {
          Ok(u) => u.format() + " UTC"
          Err(_) => ""
        }
        next_json_items.push(
          "{\"local\":\{json_escape(z.format())},\"utc\":\{json_escape(utc_s)}}",
        )
      }
    }
  }
  let prev_runs = expr.prev_n(base_dt, 5).map(fn(d) { json_escape(d.format()) })
  let diags = expr.lint().map(fn(d) { d.to_json() })
  let risk = expr.assess_risk(year=base_dt.year)
  let dst = expr.check_dst_safety()
  let opt = expr.optimize(prefer_macros=false)
  let countdown_zh = match expr.countdown_zh(base_dt) {
    Some(s) => json_escape(s)
    None => "null"
  }
  let countdown_en = match expr.countdown_en(base_dt) {
    Some(s) => json_escape(s)
    None => "null"
  }
  let posix_s = result_str_to_json(expr.to_dialect(GitHubActions))
  let spring_s = result_str_to_json(expr.to_dialect(Spring6))
  let quartz_s = result_str_to_json(expr.to_dialect(Quartz7))
  let aws_s = result_str_to_json(expr.to_dialect(AwsEventBridge))
  let sys_s = result_str_to_json(expr.to_systemd_on_calendar())
  let rrule_s = result_str_to_json(expr.to_rrule())
  let k8s_s = result_str_to_json(
    expr.to_k8s_cronjob_yaml("scheduled-task", "alpine:3.20", [
      "/bin/sh", "-c", "echo hello",
    ]),
  )
  let cal_grid = expr.render_month_calendar(base_dt.year, base_dt.month)
  let start_date = Date::from_datetime(base_dt)
  let heatmap = expr.render_weekly_heatmap(start_date)
  let explain_tbl = expr.explain().render_table()
  let (ast_raw_s, ast_fold_s) = match parse_ast(expr.raw()) {
    Ok(a) => {
      let f = a.fold_constants()
      (a.to_sexpr(), f.to_sexpr() + "\n=> " + f.pretty_print())
    }
    Err(_) =>
      match parse_ast(expr.to_canonical_string()) {
        Ok(a) => {
          let f = a.fold_constants()
          (a.to_sexpr(), f.to_sexpr() + "\n=> " + f.pretty_print())
        }
        Err(_) => ("", "")
      }
  }
  let ics_doc = expr.to_ics_calendar("Scheduled Task", base_dt, 10)
  // 24-hour distribution over 7 days starting at base_dt for SVG visual chart
  let week_end = match base_dt.add_seconds(7L * 86400L - 1L) {
    Ok(d) => d
    Err(_) => base_dt
  }
  let stats = expr.analyze_window(base_dt, week_end)
  let hourly_csv = join_strings(
    stats.hourly_distribution.map(fn(v) { "\{v}" }),
    ",",
  )
  let fmt_s = "\{fmt}"
  let risk_s = "\{risk.tier}"
  let dst_s = "\{dst.risk}"
  let sb = StringBuilder()
  sb.write_string("{\"ok\":true")
  sb.write_string(",\"detected_format\":\{json_escape(fmt_s)}")
  sb.write_string(",\"raw\":\{json_escape(expr.raw())}")
  sb.write_string(",\"canonical\":\{json_escape(expr.to_canonical_string())}")
  sb.write_string(",\"optimized\":\{json_escape(opt.optimized)}")
  sb.write_string(",\"describe_zh\":\{json_escape(expr.describe_zh())}")
  sb.write_string(",\"describe_en\":\{json_escape(expr.describe_en())}")
  sb.write_string(",\"countdown_zh\":\{countdown_zh}")
  sb.write_string(",\"countdown_en\":\{countdown_en}")
  sb.write_string(",\"health_score\":\{expr.health_score()}")
  sb.write_string(",\"risk_tier\":\{json_escape(risk_s)}")
  sb.write_string(",\"yearly_runs\":\{risk.estimated_yearly_runs}")
  sb.write_string(",\"dst_risk\":\{json_escape(dst_s)}")
  sb.write_string(",\"dst_note\":\{json_escape(dst.recommendation)}")
  sb.write_string(",\"next_runs\":[" + join_strings(next_json_items, ",") + "]")
  sb.write_string(",\"prev_runs\":[" + join_strings(prev_runs, ",") + "]")
  sb.write_string(",\"diagnostics\":[" + join_strings(diags, ",") + "]")
  sb.write_string(",\"dialects\":{")
  sb.write_string("\"github_actions\":\{posix_s}")
  sb.write_string(",\"spring6\":\{spring_s}")
  sb.write_string(",\"quartz7\":\{quartz_s}")
  sb.write_string(",\"aws_eventbridge\":\{aws_s}")
  sb.write_string(",\"systemd_timer\":\{sys_s}")
  sb.write_string(",\"rfc5545_rrule\":\{rrule_s}")
  sb.write_string(",\"k8s_cronjob\":\{k8s_s}")
  sb.write_string("}")
  sb.write_string(",\"month_calendar\":\{json_escape(cal_grid)}")
  sb.write_string(",\"weekly_heatmap\":\{json_escape(heatmap)}")
  sb.write_string(",\"explain_table\":\{json_escape(explain_tbl)}")
  sb.write_string(",\"ast_sexpr\":\{json_escape(ast_raw_s)}")
  sb.write_string(",\"ast_folded\":\{json_escape(ast_fold_s)}")
  sb.write_string(",\"ics_calendar\":\{json_escape(ics_doc)}")
  sb.write_string(",\"hourly_counts\":[" + hourly_csv + "]")
  sb.write_string("}")
  sb.to_string()
}

///|
/// Simulates an entire multi-job `crontab` document over a 24-hour window starting at `base_iso`
/// and returns a structured JSON audit report (parsed jobs, parse errors, collisions,
/// duplicate schedules, frequency rankings, and safest idle maintenance slot).
pub fn audit_crontab_json(crontab_text : String, base_iso : String) -> String {
  let win_start = match DateTime::parse_iso8601(base_iso) {
    Ok(d) => d
    Err(e) =>
      return "{\"ok\":false,\"error\":\{json_escape("invalid base datetime: \{e}")}}"
  }
  let win_end = match win_start.add_seconds(86400L) {
    Ok(d) => d
    Err(_) => win_start
  }
  let cf = parse_crontab(crontab_text)
  let sched = cf.to_scheduler()
  let conflicts = sched.detect_conflicts(win_start, win_end, limit=500)
  let dups = sched.find_duplicate_schedules()
  let ranked = sched.rank_by_frequency(win_start, win_end)
  let idle_s = match sched.longest_idle_window(win_start, win_end) {
    Some(w) => json_escape("\{w}")
    None => "null"
  }
  let err_items = cf.errors.map(fn(er) {
    json_escape("L\{er.line_number}: \{er.reason}")
  })
  let conflict_items = conflicts.map(fn(c) { json_escape("\{c}") })
  let dup_items = dups.map(fn(g) {
    let names = g.job_names.join(", ")
    json_escape("`\{g.canonical}` -> [\{names}]")
  })
  let rank_items = ranked.map(fn(r) {
    "{\"name\":\{json_escape(r.name)},\"canonical\":\{json_escape(r.canonical)},\"runs_24h\":\{r.runs_in_window},\"health\":\{r.health_score}}"
  })
  let caret_errors = lint_crontab_with_carets(crontab_text).map(fn(sp) {
    json_escape(sp.render_caret())
  })
  let all_events = sched.timeline(win_start, win_end, limit=240)
  let lane_items = all_events.map(fn(ev) {
    let min_of_day = ev.at.hour * 60 + ev.at.minute
    "{\"job\":\{json_escape(ev.job_name)},\"at\":\{json_escape(ev.at.format())},\"minute\":\{min_of_day}}"
  })
  let timeline_md = export_timeline_markdown(
    sched.timeline(win_start, win_end, limit=15),
  )
  let sb = StringBuilder()
  sb.write_string("{\"ok\":true")
  sb.write_string(",\"job_count\":\{cf.entries.length()}")
  sb.write_string(",\"env_count\":\{cf.env_vars.length()}")
  sb.write_string(",\"errors\":[" + join_strings(err_items, ",") + "]")
  sb.write_string(",\"caret_errors\":[" + join_strings(caret_errors, ",") + "]")
  sb.write_string(",\"conflicts\":[" + join_strings(conflict_items, ",") + "]")
  sb.write_string(",\"duplicates\":[" + join_strings(dup_items, ",") + "]")
  sb.write_string(",\"ranked\":[" + join_strings(rank_items, ",") + "]")
  sb.write_string(
    ",\"swimlane_events\":[" + join_strings(lane_items, ",") + "]",
  )
  sb.write_string(",\"longest_idle_slot\":\{idle_s}")
  sb.write_string(",\"timeline_markdown\":\{json_escape(timeline_md)}")
  sb.write_string("}")
  sb.to_string()
}
