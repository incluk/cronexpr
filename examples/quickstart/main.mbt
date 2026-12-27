///|
/// Minimal runnable quickstart example for `incluk/cronexpr`.
/// Run from project root with: `moon run examples/quickstart`
fn main {
  // 1. Parse a Quartz expression and render bilingual descriptions
  let expr = match @cronexpr.parse("0 9 * * MON-FRI") {
    Ok(e) => e
    Err(err) => {
      println("parse error: \{err}")
      return
    }
  }
  println("Canonical : \{expr.to_canonical_string()}")
  println("Chinese   : \{expr.describe_zh()}")
  println("English   : \{expr.describe_en()}")
  println("Health    : \{expr.health_score()}/100")

  // 2. Compute next 3 triggers after an ISO-8601 timestamp
  let base = match @cronexpr.DateTime::parse_iso8601("2026-12-25T18:00:00") {
    Ok(d) => d
    Err(err) => {
      println("datetime error: \{err}")
      return
    }
  }
  println("\nNext 3 triggers after \{base}:")
  for dt in expr.next_n(base, 3) {
    println("  + \{dt}")
  }

  // 3. Convert across AWS EventBridge, Linux systemd, and RFC 5545 RRULE
  match expr.to_dialect(@cronexpr.AwsEventBridge) {
    Ok(s) => println("\nAWS EventBridge : \{s}")
    Err(_) => ()
  }
  match expr.to_systemd_on_calendar() {
    Ok(s) => println("systemd timer   : OnCalendar=\{s}")
    Err(_) => ()
  }
  match expr.to_rrule() {
    Ok(s) => println("RFC 5545 RRULE  : \{s}")
    Err(_) => ()
  }
}
