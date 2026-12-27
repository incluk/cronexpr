# API Quick Reference — `incluk/cronexpr` (`v0.2.0`)

## 1. Compiler AST, Parsing, Caret Diagnostics & Auto-Detection
- `parse_ast(expr : String) -> Result[CronAst, CronError]` — formal algebraic syntax tree (`CronAst` / `FieldAst` / `FieldExpr`)
- `CronAst::to_sexpr()`, `pretty_print()`, `fold_constants()`, `compile()` — Lisp S-expression dump, algebraic constant folding & interval coalescing
- `parse(expr : String) -> Result[CronExpr, CronError]` — 5/6/7-field Cron & 13 `@macros`
- `parse_with_span(expr : String, source_name?, line?) -> Result[CronExpr, DiagnosticSpan]` — compiler-style column caret diagnostics
- `lint_crontab_with_carets(content : String, source_name?) -> Array[DiagnosticSpan]` — multi-line crontab caret diagnostics
- `is_valid(expr : String) -> Bool`
- `parse_aws_eventbridge(input : String) -> Result[CronExpr, CronError]`
- `parse_rrule(rrule : String) -> Result[CronExpr, CronError]` — RFC 5545 `RRULE` bidirectional parser
- `parse_systemd_on_calendar(spec : String) -> Result[CronExpr, CronError]` — Linux `systemd OnCalendar=` parser
- `parse_auto(input : String, seed_key? : String) -> Result[(DetectedFormat, CronExpr), CronError]` — 9-dialect universal parser
- `expand_hashed_cron(expr : String, seed_key : String) -> Result[CronExpr, CronError]`
- `from_natural(phrase : String) -> Result[CronExpr, CronError]` (EN & ZH)
- `render_cron_template(template : String, vars : Array[(String, String)]) -> Result[CronExpr, CronError]`

## 2. Scheduling, Bitmask Engine, Stateful Runtime & Iterators
- `CronField::bitmask() -> UInt64?` — 64-bit hardware `ctz`/`clz` bitmask representation
- `CronExpr::matches(dt)`, `next(after)`, `next_n(after, count)`, `prev(before)`, `prev_n(before, count)`
- `CronExpr::between(start, end, limit?)`, `count_between(start, end, limit?)`, `time_until_next(now)`, `avg_interval_seconds(from, samples?)`
- `CronRuntime::new(clock)`, `register_job`, `set_enabled`, `next_wakeup()`, `tick(now)`, `report_failure`, `report_success`, `export_snapshot()`, `import_snapshot(s)`
- `CronExpr::iter_from(start)` (`CronIter`), `rev_iter_from(start)` (`CronRevIter`), `filtered_iter_from(...)` (`FilteredCronIter`)
- `CompositeSchedule` (`single`, `union_exprs`, `intersection`, `difference`)

## 3. IANA DST Timezones, 24 Solar Terms, Holidays (CN Makeup Workdays) & Blackouts
- `IanaZone::parse(name)`, `name()`, `offset_at_utc(utc_seconds)`, `is_dst_at_utc(utc_seconds)`, `resolve_local(wall_dt)` (`Unambiguous` / `SpringForwardGap` / `FallBackFold`)
- `CronExpr::next_in_iana(after_utc, zone, gap_policy?)`, `next_n_in_iana(after_utc, zone, count, gap_policy?)` (`DstGapPolicy::SkipGap` / `ShiftForward`)
- `solar_term_date(year, term)`, `solar_term_on(date)`, `all_solar_terms()`, `SolarTerm::name_zh()`, `name_en()`, `solar_longitude_deg()`
- `HolidayCalendar::cn_with_qingming(year)`, `cn_fixed()`, `us_fixed()`, `us_federal()`, `weekends_only()`, `new(name)`, `add_makeup_workday(date)`, `add_floating_rule(rule)` + `CronExpr::next_with_calendar(...)`
- `DateTime::new(...)`, `parse_iso8601(s)`, `to_unix_seconds()`, `from_unix_seconds(ts)`, `day_of_week()`, `format()`
- `TimeZone::utc()`, `from_offset(h, minutes?)`, `parse(s)` & `ZonedDateTime::new(dt, tz)`, `parse_iso8601(s)`, `to_utc()`, `with_tz(target)`
- `CronExpr::next_in_tz(zdt)`, `next_n_in_tz(zdt, count)`, `prev_in_tz(zdt)`
- `TimeWindow::new(label, start, end)` + `CronExpr::next_outside_blackouts(...)`
- `find_global_meeting_hours(zones)` & `suggest_global_standup_cron(zones)`

## 4. Analysis, Linting, Guardrails & FinOps
- `CronExpr::lint()`, `has_warnings()`, `health_score()`, `suggest_macro()`, `optimize(prefer_macros?)`
- `CronExpr::check_dst_safety()`, `assess_risk(year?)`, `check_quota(start, end, policy)`
- `CronExpr::check_execution_overlap(start, end, duration_secs)`
- `CronExpr::analyze_window(start, end)`, `estimate_monthly_runs(y, m)`, `estimate_yearly_runs(y)`
- `CronExpr::estimate_monthly_cost(y, m, model)`, `estimate_yearly_cost(y, model)`
- `CronExpr::simulate_sla(start, end, outages, target_bps?)`
- `CronExpr::recover_misfires(last_run, now, policy, max_catchup?)`
- `CronExpr::diff(other)`, `trigger_delta(other, start, end)`, `jaccard_similarity_bps(other, start, end)`, `equivalent(other)`

## 5. Multi-Job Scheduler, DAG & Fleet Tools
- `Scheduler::new()`, `add_job`, `remove_job`, `set_enabled`, `next_due`, `timeline`, `detect_conflicts`, `jittered_timeline`, `rank_by_frequency`, `find_idle_windows`, `longest_idle_window`, `find_duplicate_schedules`
- `ScheduleDag::new()`, `add_job`, `topological_order()`, `audit_ordering(start, end)`
- `stagger_hourly`, `stagger_daily`, `stagger_interval`

## 6. Descriptions, Visualization, Dialects, Studio FFI & Exporters
- `CronExpr::describe_zh()`, `describe_en()`, `countdown_zh(now)`, `countdown_en(now)`
- `CronExpr::explain().render_table()`, `render_month_calendar(y, m)`, `render_weekly_heatmap(start_date)`
- `CronExpr::to_dialect(dialect)`, `to_systemd_on_calendar()`, `to_k8s_cronjob_yaml(...)`, `to_rrule()`, `to_ics_calendar(...)`, `to_json()`
- `parse_crontab(text)`, `migrate_crontab_to_k8s(text, image)`, `parse_job_config(text)`
- `export_timeline_csv`, `export_timeline_markdown`, `export_timeline_ndjson`
- `inspect_schedule_json(input, base_iso, tz_str?, seed_key?)`, `audit_crontab_json(crontab_text, base_iso)`
- `run_cli(args : Array[String]) -> (Int, String)`
