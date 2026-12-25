# Changelog

All notable changes to `incluk/cronexpr` are documented in this file.

## [0.1.0] - 2026-12-24

### Added
- **Core Parser & Calendar Engine**: 5-field, 6-field (seconds), and 7-field Quartz (year) Cron parsing; 13 `@` macros; Quartz `L`/`L-n`/`LW`/`nW`/`dL`/`d#n` modifiers; Vixie DOM/DOW union semantics; Gregorian leap-year `DateTime` and $O(1)$ Howard Hinnant Unix timestamp conversion.
- **Formatting & Static Analysis**: Canonical range/step compression (`to_canonical_string`), semantic equivalence (`equivalent`), 6-rule static Cron Linter (`E001`/`W001`–`W003`/`I001`–`I002`) with 0–100 `health_score`, and field-level `CronDiff` + `trigger_delta`.
- **Timezones, Holidays & Windows**: ISO-8601 `DateTime`/`ZonedDateTime` parsing, `TimeZone` offset conversion, `HolidayCalendar` (CN/US fixed presets + custom dates) with `Skip`/`NextBusinessDay`/`PrevBusinessDay` policies, and `TimeWindow` blackout filtering.
- **Scheduling, Streaming & Recovery**: Stateful `CronIter`, `CronRevIter`, and `FilteredCronIter`; multi-job `Scheduler` with `detect_conflicts` and deterministic FNV-1a `Jitter`; outage `recover_misfires` (`IgnoreMissed`/`FireOnceNow`/`FireAllMissed`); `LoadStats` with 24-hour ASCII histogram.
- **DevOps Ecosystem Interop**: Unix `crontab` file parser/serializer, cross-platform `CronDialect` converter (`Posix5`/`GitHubActions`/`Spring6`/`Quartz6`/`Quartz7`/`AwsEventBridge`), Linux `systemd.timer` `OnCalendar=` generator, Kubernetes `batch/v1 CronJob` YAML generator, RFC 5545 `RRULE` & `.ics` iCalendar exporter, bilingual natural-language parser (`from_natural`), bilingual describer (`describe_zh`/`describe_en`), zero-dependency JSON export, and pure `run_cli` subcommand dispatcher.
- **Enterprise Guardrails & Composition**: `CompositeSchedule` set algebra (`Union`/`Intersection`/`Difference`), execution duration overlap & peak concurrency analyzer (`check_execution_overlap`), `QuotaPolicy` rate-limit guardrails (`check_quota`), Jenkins-style `H` hashed Cron expander (`expand_hashed_cron`), `ScheduleDag` ETL dependency topological sort & ordering audit, SRE SLA delivery simulator (`simulate_sla`), field-by-field `CronExplanation` ASCII table, and ASCII monthly calendar grid visualizer (`render_month_calendar`).
- **Verification**: 62 passing unit tests across 26 test files (including property-based invariants across 18 Cron archetypes), Wasm-GC and JS multi-target build verification, and a 24-scenario runnable showcase in `cmd/main`.
