///|
/// Pure, testable CLI subcommand dispatcher for `cronexpr`.
/// Returns `(exit_code, output_text)` where `exit_code == 0` indicates success.
///
/// Supported subcommands:
/// - `help`
/// - `parse <expr>`
/// - `next <expr> <iso_datetime> [count]`
/// - `prev <expr> <iso_datetime> [count]`
/// - `lint <expr>`
/// - `diff <expr1> <expr2>`
/// - `natural <phrase>`
/// - `dialect <github|posix|spring|quartz6|quartz7|aws|systemd> <expr>`
/// - `json <expr>`
pub fn run_cli(args : Array[String]) -> (Int32, String) {
  if args.length() == 0 || args[0] == "help" || args[0] == "--help" {
    let usage =
      #|cronexpr CLI — MoonBit Cron Engine
      #|Commands:
      #|  parse <expr>                       Parse, normalize, and describe in ZH/EN
      #|  auto <input>                       Auto-detect dialect (POSIX/AWS/H/Natural)
      #|  next <expr> <iso_dt> [count]       Show next N trigger times
      #|  prev <expr> <iso_dt> [count]       Show previous N trigger times
      #|  lint <expr>                        Run static linter and show health score
      #|  diff <expr1> <expr2>               Compare two Cron expressions
      #|  natural <phrase>                   Parse English/Chinese phrase into Cron
      #|  dialect <target> <expr>            Convert to github/spring/quartz6/quartz7/aws/systemd
      #|  explain <expr>                     Show field-by-field diagnostic table
      #|  calendar <expr> <year> <month>     Render ASCII monthly trigger calendar
      #|  rrule <expr>                       Convert Cron to RFC 5545 RRULE
      #|  json <expr>                        Export structured JSON summary
    return (0, usage)
  }
  match args[0] {
    "auto" => {
      if args.length() < 2 {
        return (1, "usage: auto <input>")
      }
      match parse_auto(args[1]) {
        Ok((fmt, e)) =>
          (
            0,
            "format: \{fmt}\ncanonical: \{e.to_canonical_string()}\nzh: \{e.describe_zh()}",
          )
        Err(err) => (1, "error: \{err}")
      }
    }
    "parse" => {
      if args.length() < 2 {
        return (1, "usage: parse <expr>")
      }
      match parse(args[1]) {
        Ok(e) =>
          (
            0,
            "canonical: \{e.to_canonical_string()}\nzh: \{e.describe_zh()}\nen: \{e.describe_en()}",
          )
        Err(err) => (1, "error: \{err}")
      }
    }
    "next" | "prev" => {
      if args.length() < 3 {
        return (1, "usage: \{args[0]} <expr> <iso_datetime> [count]")
      }
      let expr = match parse(args[1]) {
        Ok(e) => e
        Err(err) => return (1, "error: \{err}")
      }
      let base = match DateTime::parse_iso8601(args[2]) {
        Ok(d) => d
        Err(err) => return (1, "error: \{err}")
      }
      let count = if args.length() >= 4 {
        match parse_nonneg_int(args[3]) {
          Some(n) => if n > 0 { n } else { 1 }
          None => return (1, "error: invalid count '\{args[3]}'")
        }
      } else {
        3
      }
      let list = if args[0] == "next" {
        expr.next_n(base, count)
      } else {
        expr.prev_n(base, count)
      }
      let lines = list.map(fn(d) { d.format() })
      (0, join_strings(lines, "\n"))
    }
    "lint" => {
      if args.length() < 2 {
        return (1, "usage: lint <expr>")
      }
      match parse(args[1]) {
        Err(err) => (1, "error: \{err}")
        Ok(e) => {
          let sb = StringBuilder()
          sb.write_string("health_score: \{e.health_score()}/100")
          for d in e.lint() {
            sb.write_string("\n\{d}")
          }
          (0, sb.to_string())
        }
      }
    }
    "diff" => {
      if args.length() < 3 {
        return (1, "usage: diff <expr1> <expr2>")
      }
      match (parse(args[1]), parse(args[2])) {
        (Ok(a), Ok(b)) => {
          let d = a.diff(b)
          (0, "zh: \{d.summary_zh()}\nen: \{d.summary_en()}")
        }
        (Err(e), _) => (1, "error: \{e}")
        (_, Err(e)) => (1, "error: \{e}")
      }
    }
    "natural" => {
      if args.length() < 2 {
        return (1, "usage: natural <phrase>")
      }
      match from_natural(args[1]) {
        Ok(e) => (0, e.to_canonical_string())
        Err(err) => (1, "error: \{err}")
      }
    }
    "dialect" => {
      if args.length() < 3 {
        return (1, "usage: dialect <target> <expr>")
      }
      let expr = match parse(args[2]) {
        Ok(e) => e
        Err(err) => return (1, "error: \{err}")
      }
      let res = match to_ascii_upper(args[1]) {
        "POSIX" | "POSIX5" => expr.to_dialect(Posix5)
        "GITHUB" | "GHA" => expr.to_dialect(GitHubActions)
        "SPRING" | "SPRING6" => expr.to_dialect(Spring6)
        "QUARTZ" | "QUARTZ6" => expr.to_dialect(Quartz6)
        "QUARTZ7" => expr.to_dialect(Quartz7)
        "AWS" | "EVENTBRIDGE" => expr.to_dialect(AwsEventBridge)
        "SYSTEMD" => expr.to_systemd_on_calendar()
        _ => return (1, "error: unknown dialect '\{args[1]}'")
      }
      match res {
        Ok(s) => (0, s)
        Err(err) => (1, "error: \{err}")
      }
    }
    "explain" => {
      if args.length() < 2 {
        return (1, "usage: explain <expr>")
      }
      match parse(args[1]) {
        Ok(e) => (0, e.explain().render_table())
        Err(err) => (1, "error: \{err}")
      }
    }
    "calendar" => {
      if args.length() < 4 {
        return (1, "usage: calendar <expr> <year> <month>")
      }
      let expr = match parse(args[1]) {
        Ok(e) => e
        Err(err) => return (1, "error: \{err}")
      }
      match (parse_nonneg_int(args[2]), parse_nonneg_int(args[3])) {
        (Some(y), Some(m)) => (0, expr.render_month_calendar(y, m))
        _ => (1, "error: invalid year or month")
      }
    }
    "rrule" => {
      if args.length() < 2 {
        return (1, "usage: rrule <expr>")
      }
      match parse(args[1]) {
        Ok(e) =>
          match e.to_rrule() {
            Ok(rr) => (0, rr)
            Err(err) => (1, "error: \{err}")
          }
        Err(err) => (1, "error: \{err}")
      }
    }
    "json" => {
      if args.length() < 2 {
        return (1, "usage: json <expr>")
      }
      match parse(args[1]) {
        Ok(e) => (0, e.to_json())
        Err(err) => (1, "error: \{err}")
      }
    }
    cmd => (1, "error: unknown command '\{cmd}' (run 'help' for usage)")
  }
}
