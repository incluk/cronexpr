///|
fn replace_all_substring(
  haystack : String,
  needle : String,
  replacement : String,
) -> String {
  let hc = haystack.to_array()
  let nc = needle.to_array()
  let nlen = nc.length()
  if nlen == 0 || hc.length() < nlen {
    return haystack
  }
  let sb = StringBuilder()
  let mut i = 0
  while i < hc.length() {
    let mut matched = true
    if i + nlen <= hc.length() {
      for j = 0; j < nlen; j = j + 1 {
        if hc[i + j] != nc[j] {
          matched = false
          break
        }
      }
    } else {
      matched = false
    }
    if matched {
      sb.write_string(replacement)
      i += nlen
    } else {
      sb.write_char(hc[i])
      i += 1
    }
  }
  sb.to_string()
}

///|
/// Renders a parameterized Cron template with `{{key}}` placeholders and parses
/// the resulting expression into a validated `CronExpr`.
///
/// Example: `render_cron_template("{{min}} {{hr}} * * {{days}}", [("min", "30"), ("hr", "9"), ("days", "1-5")])`
pub fn render_cron_template(
  template : String,
  vars : Array[(String, String)],
) -> Result[CronExpr, CronError] {
  let mut rendered = template
  for pair in vars {
    let (k, v) = pair
    rendered = replace_all_substring(rendered, "{{" + k + "}}", v)
  }
  if rendered.contains("{{") || rendered.contains("}}") {
    return Err(
      InvalidFieldValue("template", "unresolved placeholder in '\{rendered}'"),
    )
  }
  parse(rendered)
}
