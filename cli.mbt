///|
fn build_cli_command() -> @argparse.Command {
  @argparse.Command(
    "cronexpr",
    version="0.2.0",
    about="cronexpr CLI — Zero-dependency MoonBit Cron, Calendar & Multi-Dialect Engine",
    subcommand_required=true,
    arg_required_else_help=true,
    subcommands=[
      @argparse.Command(
        "parse",
        about="Parse, normalize, and describe a Cron expression in ZH/EN",
        flags=[
          @argparse.FlagArg(
            "caret",
            long="caret",
            about="Render compiler-style source-span caret diagnostics on error",
          ),
        ],
        positionals=[
          @argparse.PositionArg("expr", about="5/6/7-field Cron or @macro"),
        ],
      ),
      @argparse.Command(
        "auto",
        about="Auto-detect dialect (POSIX/Quartz/AWS/RRULE/systemd/Jenkins H/Natural)",
        options=[
          @argparse.OptionArg(
            "seed",
            long="seed",
            default_values=["default"],
            about="Seed key for Jenkins H-hashed expressions",
          ),
        ],
        positionals=[@argparse.PositionArg("input", about="Schedule string")],
      ),
      @argparse.Command(
        "next",
        about="Compute upcoming trigger timestamps strictly after an ISO-8601 datetime",
        options=[
          @argparse.OptionArg(
            "tz",
            long="tz",
            about="Optional timezone (e.g. +08:00, UTC, EST) for zoned output",
          ),
          @argparse.OptionArg(
            "holiday",
            long="holiday",
            about="Optional holiday calendar filter (cn | us | us_federal | weekends)",
          ),
        ],
        positionals=[
          @argparse.PositionArg("expr", about="Cron expression"),
          @argparse.PositionArg("iso_dt", about="Base ISO-8601 timestamp"),
          @argparse.PositionArg(
            "count",
            default_values=["3"],
            about="Number of triggers to compute",
          ),
        ],
      ),
      @argparse.Command(
        "prev",
        about="Compute previous trigger timestamps strictly before an ISO-8601 datetime",
        positionals=[
          @argparse.PositionArg("expr", about="Cron expression"),
          @argparse.PositionArg("iso_dt", about="Base ISO-8601 timestamp"),
          @argparse.PositionArg(
            "count",
            default_values=["3"],
            about="Number of triggers to compute",
          ),
        ],
      ),
      @argparse.Command(
        "lint",
        about="Run static linter, health score, and optional CI strict gate",
        flags=[
          @argparse.FlagArg(
            "strict",
            short='s',
            long="strict",
            about="Exit with status 1 if any Warning or Error diagnostic is found",
          ),
        ],
        positionals=[@argparse.PositionArg("expr", about="Cron expression")],
      ),
      @argparse.Command(
        "diff",
        about="Compare two Cron expressions semantically field by field",
        positionals=[
          @argparse.PositionArg("expr1", about="Original Cron expression"),
          @argparse.PositionArg("expr2", about="Updated Cron expression"),
        ],
      ),
      @argparse.Command(
        "natural",
        about="Convert English or Chinese natural-language schedule into Cron",
        positionals=[@argparse.PositionArg("phrase", about="Natural phrase")],
      ),
      @argparse.Command(
        "dialect",
        about="Convert Cron to github/posix/spring/quartz6/quartz7/aws/systemd",
        positionals=[
          @argparse.PositionArg("target", about="Target platform dialect"),
          @argparse.PositionArg("expr", about="Cron expression"),
        ],
      ),
      @argparse.Command(
        "export",
        about="Export schedule to .ics iCalendar, Kubernetes CronJob YAML, or RRULE (pipeable to file)",
        options=[
          @argparse.OptionArg(
            "format",
            short='f',
            long="format",
            default_values=["ics"],
            about="Output format: ics | k8s | rrule | systemd | aws",
          ),
          @argparse.OptionArg(
            "name",
            long="name",
            default_values=["scheduled-job"],
            about="Job or calendar event name",
          ),
          @argparse.OptionArg(
            "image",
            long="image",
            default_values=["alpine:3.20"],
            about="Container image for Kubernetes CronJob export",
          ),
          @argparse.OptionArg(
            "start",
            long="start",
            default_values=["2026-12-28T00:00:00"],
            about="Start ISO-8601 timestamp for .ics event generation",
          ),
          @argparse.OptionArg(
            "count",
            short='n',
            long="count",
            default_values=["5"],
            about="Number of VEVENT occurrences for .ics export",
          ),
        ],
        positionals=[@argparse.PositionArg("expr", about="Cron expression")],
      ),
      @argparse.Command(
        "ast",
        about="Dump formal CronAst S-expression and constant-folded AST",
        positionals=[@argparse.PositionArg("expr", about="Cron expression")],
      ),
      @argparse.Command(
        "explain",
        about="Show field-by-field structural diagnostic table",
        positionals=[@argparse.PositionArg("expr", about="Cron expression")],
      ),
      @argparse.Command(
        "calendar",
        about="Render ASCII monthly trigger calendar grid",
        positionals=[
          @argparse.PositionArg("expr", about="Cron expression"),
          @argparse.PositionArg("year", about="4-digit year"),
          @argparse.PositionArg("month", about="Month 1..12"),
        ],
      ),
      @argparse.Command(
        "heatmap",
        about="Render 7x24 ASCII weekly execution intensity heatmap",
        positionals=[
          @argparse.PositionArg("expr", about="Cron expression"),
          @argparse.PositionArg("start_date", about="YYYY-MM-DD start date"),
        ],
      ),
      @argparse.Command(
        "rrule",
        about="Convert Cron expression to RFC 5545 RRULE",
        positionals=[@argparse.PositionArg("expr", about="Cron expression")],
      ),
      @argparse.Command(
        "json",
        about="Export structured JSON inspection summary",
        positionals=[@argparse.PositionArg("expr", about="Cron expression")],
      ),
    ],
  )
}

///|
fn get_arg_val(m : @argparse.Matches, key : String) -> String? {
  match m.values.get(key) {
    Some(arr) => if arr.length() > 0 { Some(arr[0]) } else { None }
    None => None
  }
}

///|
fn get_flag_bool(m : @argparse.Matches, key : String) -> Bool {
  match m.flags.get(key) {
    Some(b) => b
    None => false
  }
}

///|
/// Declarative `@argparse`-powered CLI dispatcher for `cronexpr`.
/// Returns `(exit_code, output_text)` where `exit_code == 0` indicates success.
pub fn run_cli(args : Array[String]) -> (Int32, String) {
  let cmd = build_cli_command()
  if args.length() == 0 ||
    args[0] == "help" ||
    args[0] == "--help" ||
    args[0] == "-h" {
    return (0, cmd.render_help())
  }
  match cmd.parse_outcome(argv=args[:]) {
    Help(text) => (0, text)
    Version(text) => (0, text)
    Failed(err) => (1, "error: \{err}")
    Parsed(root) =>
      match root.subcommand {
        None => (0, cmd.render_help())
        Some((sub_name, sub)) => dispatch_subcommand(sub_name, sub)
      }
  }
}

///|
fn dispatch_subcommand(
  sub_name : String,
  sub : @argparse.Matches,
) -> (Int32, String) {
  match sub_name {
    "parse" => {
      let raw = match get_arg_val(sub, "expr") {
        Some(v) => v
        None => return (1, "usage: parse <expr>")
      }
      if get_flag_bool(sub, "caret") {
        match parse_with_span(raw) {
          Ok(e) =>
            (
              0,
              "canonical: \{e.to_canonical_string()}\nzh: \{e.describe_zh()}\nen: \{e.describe_en()}",
            )
          Err(span) => (1, span.render_caret())
        }
      } else {
        match parse_with_span(raw) {
          Ok(e) =>
            (
              0,
              "canonical: \{e.to_canonical_string()}\nzh: \{e.describe_zh()}\nen: \{e.describe_en()}",
            )
          Err(span) => (1, span.render_caret())
        }
      }
    }
    "auto" => {
      let raw = match get_arg_val(sub, "input") {
        Some(v) => v
        None => return (1, "usage: auto <input>")
      }
      let seed = get_arg_val(sub, "seed").unwrap_or("default")
      match parse_auto(raw, seed_key=seed) {
        Ok((fmt, e)) =>
          (
            0,
            "format: \{fmt}\ncanonical: \{e.to_canonical_string()}\nzh: \{e.describe_zh()}",
          )
        Err(err) => (1, "error: \{err}")
      }
    }
    "next" | "prev" => {
      let raw_expr = match get_arg_val(sub, "expr") {
        Some(v) => v
        None => return (1, "usage: \{sub_name} <expr> <iso_dt> [count]")
      }
      let iso = match get_arg_val(sub, "iso_dt") {
        Some(v) => v
        None => return (1, "usage: \{sub_name} <expr> <iso_dt> [count]")
      }
      let count_s = get_arg_val(sub, "count").unwrap_or("3")
      let expr = match parse_with_span(raw_expr) {
        Ok(e) => e
        Err(span) => return (1, span.render_caret())
      }
      let base = match DateTime::parse_iso8601(iso) {
        Ok(d) => d
        Err(err) => return (1, "error: \{err}")
      }
      let count = match parse_nonneg_int(count_s) {
        Some(n) => if n > 0 { n } else { 1 }
        None => return (1, "error: invalid count '\{count_s}'")
      }
      if sub_name == "next" {
        match get_arg_val(sub, "tz") {
          Some(tz_raw) =>
            match IanaZone::parse(tz_raw) {
              Ok(iana) => {
                let u_ts = match iana.resolve_local(base) {
                  Unambiguous(u, _, _) => u
                  SpringForwardGap(u, _) => u
                  FallBackFold(u, _, _, _) => u
                }
                let base_u = DateTime::from_unix_seconds(u_ts).unwrap_or(base)
                let z_runs = expr
                  .next_n_in_iana(base_u, iana, count)
                  .map(fn(p) { p.1.format() })
                return (0, join_strings(z_runs, "\n"))
              }
              Err(_) => {
                let tz = match TimeZone::parse(tz_raw) {
                  Ok(t) => t
                  Err(err) => return (1, "error: \{err}")
                }
                let zdt = ZonedDateTime::new(base, tz)
                let z_runs = expr
                  .next_n_in_tz(zdt, count)
                  .map(fn(z) { z.format() })
                return (0, join_strings(z_runs, "\n"))
              }
            }
          None => ()
        }
        match get_arg_val(sub, "holiday") {
          Some(h_raw) => {
            let cal = match to_ascii_upper(h_raw) {
              "CN" => HolidayCalendar::cn_fixed()
              "CN_QINGMING" => HolidayCalendar::cn_with_qingming(base.year)
              "US" => HolidayCalendar::us_fixed()
              "US_FEDERAL" => HolidayCalendar::us_federal()
              "WEEKENDS" => HolidayCalendar::weekends_only()
              _ => return (1, "error: unknown holiday calendar '\{h_raw}'")
            }
            let list = expr.next_n_with_calendar(
              base,
              count,
              cal,
              NextBusinessDay,
            )
            return (0, join_strings(list.map(fn(d) { d.format() }), "\n"))
          }
          None => ()
        }
      }
      let list = if sub_name == "next" {
        expr.next_n(base, count)
      } else {
        expr.prev_n(base, count)
      }
      (0, join_strings(list.map(fn(d) { d.format() }), "\n"))
    }
    "lint" => {
      let raw = match get_arg_val(sub, "expr") {
        Some(v) => v
        None => return (1, "usage: lint <expr>")
      }
      let strict = get_flag_bool(sub, "strict")
      match parse_with_span(raw) {
        Err(span) => (1, span.render_caret())
        Ok(e) => {
          let sb = StringBuilder()
          sb.write_string("health_score: \{e.health_score()}/100")
          for d in e.lint() {
            sb.write_string("\n\{d}")
          }
          let code = if strict && e.has_warnings() { 1 } else { 0 }
          (code, sb.to_string())
        }
      }
    }
    "diff" => {
      let r1 = get_arg_val(sub, "expr1").unwrap_or("")
      let r2 = get_arg_val(sub, "expr2").unwrap_or("")
      match (parse_with_span(r1), parse_with_span(r2)) {
        (Ok(a), Ok(b)) => {
          let d = a.diff(b)
          (0, "zh: \{d.summary_zh()}\nen: \{d.summary_en()}")
        }
        (Err(s), _) => (1, s.render_caret())
        (_, Err(s)) => (1, s.render_caret())
      }
    }
    "natural" => {
      let phrase = get_arg_val(sub, "phrase").unwrap_or("")
      match from_natural(phrase) {
        Ok(e) => (0, e.to_canonical_string())
        Err(err) => (1, "error: \{err}")
      }
    }
    "dialect" => {
      let target = get_arg_val(sub, "target").unwrap_or("")
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      let expr = match parse_with_span(raw) {
        Ok(e) => e
        Err(span) => return (1, span.render_caret())
      }
      let res = match to_ascii_upper(target) {
        "POSIX" | "POSIX5" => expr.to_dialect(Posix5)
        "GITHUB" | "GHA" => expr.to_dialect(GitHubActions)
        "SPRING" | "SPRING6" => expr.to_dialect(Spring6)
        "QUARTZ" | "QUARTZ6" => expr.to_dialect(Quartz6)
        "QUARTZ7" => expr.to_dialect(Quartz7)
        "AWS" | "EVENTBRIDGE" => expr.to_dialect(AwsEventBridge)
        "SYSTEMD" => expr.to_systemd_on_calendar()
        _ => return (1, "error: unknown dialect '\{target}'")
      }
      match res {
        Ok(s) => (0, s)
        Err(err) => (1, "error: \{err}")
      }
    }
    "export" => {
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      let fmt = to_ascii_upper(get_arg_val(sub, "format").unwrap_or("ics"))
      let name = get_arg_val(sub, "name").unwrap_or("scheduled-job")
      let image = get_arg_val(sub, "image").unwrap_or("alpine:3.20")
      let start_s = get_arg_val(sub, "start").unwrap_or("2026-12-28T00:00:00")
      let count_s = get_arg_val(sub, "count").unwrap_or("5")
      let (_, expr) = match parse_auto(raw) {
        Ok(p) => p
        Err(err) => return (1, "error: \{err}")
      }
      match fmt {
        "ICS" => {
          let start_dt = match DateTime::parse_iso8601(start_s) {
            Ok(d) => d
            Err(err) => return (1, "error: \{err}")
          }
          let cnt = parse_nonneg_int(count_s).unwrap_or(5)
          (0, expr.to_ics_calendar(name, start_dt, cnt))
        }
        "K8S" | "YAML" =>
          match
            expr.to_k8s_cronjob_yaml(name, image, ["/bin/sh", "-c", "echo ok"]) {
            Ok(y) => (0, y)
            Err(err) => (1, "error: \{err}")
          }
        "RRULE" =>
          match expr.to_rrule() {
            Ok(r) => (0, r)
            Err(err) => (1, "error: \{err}")
          }
        "SYSTEMD" =>
          match expr.to_systemd_on_calendar() {
            Ok(s) => (0, s)
            Err(err) => (1, "error: \{err}")
          }
        "AWS" =>
          match expr.to_dialect(AwsEventBridge) {
            Ok(s) => (0, s)
            Err(err) => (1, "error: \{err}")
          }
        _ => (1, "error: unknown export format '\{fmt}'")
      }
    }
    "ast" => {
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      match parse_ast(raw) {
        Ok(a) => {
          let folded = a.fold_constants()
          (
            0,
            "raw_ast   : \{a.to_sexpr()}\nfolded_ast: \{folded.to_sexpr()}\nfolded    : \{folded.pretty_print()}",
          )
        }
        Err(span) => (1, span.render_caret())
      }
    }
    "explain" => {
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      match parse_with_span(raw) {
        Ok(e) => (0, e.explain().render_table())
        Err(span) => (1, span.render_caret())
      }
    }
    "calendar" => {
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      let ys = get_arg_val(sub, "year").unwrap_or("")
      let ms = get_arg_val(sub, "month").unwrap_or("")
      let expr = match parse_with_span(raw) {
        Ok(e) => e
        Err(span) => return (1, span.render_caret())
      }
      match (parse_nonneg_int(ys), parse_nonneg_int(ms)) {
        (Some(y), Some(m)) => (0, expr.render_month_calendar(y, m))
        _ => (1, "error: invalid year or month")
      }
    }
    "heatmap" => {
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      let ds = get_arg_val(sub, "start_date").unwrap_or("")
      let expr = match parse_with_span(raw) {
        Ok(e) => e
        Err(span) => return (1, span.render_caret())
      }
      let dt = match DateTime::parse_iso8601(ds) {
        Ok(d) => Date::from_datetime(d)
        Err(err) => return (1, "error: \{err}")
      }
      (0, expr.render_weekly_heatmap(dt))
    }
    "rrule" => {
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      match parse_with_span(raw) {
        Ok(e) =>
          match e.to_rrule() {
            Ok(rr) => (0, rr)
            Err(err) => (1, "error: \{err}")
          }
        Err(span) => (1, span.render_caret())
      }
    }
    "json" => {
      let raw = get_arg_val(sub, "expr").unwrap_or("")
      match parse_with_span(raw) {
        Ok(e) => (0, e.to_json())
        Err(span) => (1, span.render_caret())
      }
    }
    cmd => (1, "error: unknown command '\{cmd}'")
  }
}
