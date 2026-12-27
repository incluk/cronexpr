# Changelog

All notable changes to `incluk/cronexpr` are documented in this file.

## [0.2.0] - 2026-12-28

### Added
- **Compiler-Grade Formal `CronAst` & Optimizer (`ast.mbt`)**: Full algebraic syntax tree (`CronAst`, `FieldAst`, `FieldExpr`) preserving surface syntax (`Wildcard`, `NoSpecific`, `Literal`, `Range`, `Step`, `LastDay`, `LastDayMinus`, `LastWeekday`, `NearestWeekdayNode`, `LastDow`, `NthDow`), Lisp S-expression dumper (`to_sexpr`), pretty-printer (`pretty_print`), and constant-folding / interval-coalescing pass (`fold_constants`) with semantic roundtrip equivalence verification.
- **Zero-Dependency Rule-Based IANA DST Engine (`iana_tz.mbt`)**: Built-in Daylight Saving Time transition rules for 14 major global IANA zones across North America, Europe/UK, Asia, and Southern Hemisphere Oceania (`America/New_York`, `America/Chicago`, `America/Denver`, `America/Los_Angeles`, `Europe/London`, `Europe/Berlin`, `Europe/Paris`, `Asia/Shanghai`, `Asia/Tokyo`, `Asia/Singapore`, `Asia/Kolkata`, `Australia/Sydney`, `Pacific/Auckland`, `UTC`), 3-way `WallTimeResolution` (`Unambiguous`, `SpringForwardGap`, `FallBackFold`), and `next_in_iana` / `next_n_in_iana` with `SkipGap` and `ShiftForward` policies.
- **Astronomical 24 Chinese Solar Terms (`solar_terms.mbt`)**: Fixed-point solar-longitude computation of all 24 traditional Chinese Solar Terms (`二十四节气`, `1970..2099`) and `HolidayCalendar::cn_with_qingming(year)` automatically resolving the floating statutory Qingming Festival (`清明节`, April 4 vs April 5).
- **CLI, Playground & `wasm-gc` Browser Studio Upgrades**: Added `ast <expr>` CLI subcommand, IANA timezone `--tz` & `cn_qingming` `--holiday` support, `CronAst` S-Expression inspector panel, IANA DST presets, and `#expr=...` URL permalink sharing in `web/index.html`.

### Fixed
- `CronExpr::equivalent` now compares semantic field value sets on `second`/`minute`/`hour`/`month`/`year` (`0-59/1 == *`) while preserving `is_wildcard` on `day_of_month`/`day_of_week` where POSIX/Vixie OR-vs-AND wildcard semantics differ.

## [0.1.1] - 2026-12-27

### Added
- Declarative `@argparse` CLI (`--version`, `--strict`, `--tz`, `--holiday`, `export -f ics|k8s|rrule|systemd|aws`) and `rustc`/`moonc`-style `DiagnosticSpan` source-column caret diagnostics.
- Zero-import `wasm-gc` binary (`web/cronexpr.wasm`) + SVG 24-hour swimlane/density Browser Studio with one-click `.ics`, `k8s-cronjob.yaml`, and `crontab-audit-report.md` downloads.
- Minimal runnable `examples/quickstart`, `.moonignore`, `.gitattributes`, and GitHub Pages CI deployment workflow.

## [0.1.0] - 2026-12-26

### Added
- **Bitmask-Accelerated Core Engine**: 5-field, 6-field (seconds), and 7-field Quartz (year) Cron parsing; 13 `@` macros; Quartz `L`/`L-n`/`LW`/`nW`/`dL`/`d#n` modifiers; `UInt64` hardware `ctz`/`clz` $O(1)$ field bitmask lookup and $O(1)$ DOM / cyclic 7-bit DOW day-jump acceleration (~191 ns/trigger in `moon bench --release`); Gregorian leap-year `DateTime` and $O(1)$ Howard Hinnant Unix timestamp conversion.
- **9-Dialect Bidirectional Interop, `@argparse` CLI & `wasm-gc` Browser Studio**: Universal `parse_auto` and bidirectional converters across POSIX, GitHub Actions, Spring 6, Quartz 6/7, AWS EventBridge (`cron(...)`), RFC 5545 `RRULE` (`parse_rrule` / `to_rrule` / `.ics`), Linux `systemd.timer` (`parse_systemd_on_calendar` / `to_systemd_on_calendar`), Jenkins `H`-hashed Cron, Kubernetes `CronJob` YAML, and EN/ZH natural language.
- **Stateful Runtime, Holidays (incl. CN Makeup Workdays) & Enterprise Guardrails**: Embeddable tick-driven `CronRuntime` with `next_wakeup`, misfire catch-up, retry backoff, and crash-safe `export_snapshot`/`import_snapshot`; `HolidayCalendar` supporting Chinese weekend makeup workdays (`add_makeup_workday`) and US Federal floating weekday rules; 6-rule static Linter, `ScheduleDag` ETL dependency audit, SLA simulator, micro-unit FinOps cost forecaster, and fleet auto-staggering solvers.
