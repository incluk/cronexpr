///|
/// JS/WebAssembly bridge exporting `incluk/cronexpr` capabilities directly to browser UIs.
#export_name("inspect_schedule")
pub fn inspect_schedule(
  input : String,
  base_iso : String,
  tz_str : String,
  seed_key : String,
) -> String {
  @cronexpr.inspect_schedule_json(input, base_iso, tz_str~, seed_key~)
}

///|
/// Audits a multi-job crontab string over 24 hours from `base_iso` and returns JSON.
#export_name("audit_crontab")
pub fn audit_crontab(crontab_text : String, base_iso : String) -> String {
  @cronexpr.audit_crontab_json(crontab_text, base_iso)
}

///|
/// Executes a space-separated CLI command line (supporting single/double quotes) via `run_cli`.
#export_name("run_cli_line")
pub fn run_cli_line(cmd_line : String) -> String {
  let args : Array[String] = []
  let sb = StringBuilder()
  let mut quote_ch : Char = '\u0000'
  let mut in_token = false
  for ch in cmd_line {
    if quote_ch != '\u0000' {
      if ch == quote_ch {
        quote_ch = '\u0000'
      } else {
        sb.write_char(ch)
      }
      in_token = true
    } else if ch == '"' || ch == '\'' {
      quote_ch = ch
      in_token = true
    } else if ch == ' ' || ch == '\t' {
      if in_token {
        args.push(sb.to_string())
        sb.reset()
        in_token = false
      }
    } else {
      sb.write_char(ch)
      in_token = true
    }
  }
  if in_token {
    args.push(sb.to_string())
  }
  let (code, out) = @cronexpr.run_cli(args)
  "[exit=\{code}]\n\{out}"
}
