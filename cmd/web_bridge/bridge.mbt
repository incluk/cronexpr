///|
/// Shared UTF-8 byte buffers enabling zero-import `wasm-gc` & `wasm` browser FFI
/// without requiring non-standard host string bindings.
let wasm_in_buf : Array[Byte] = []

///|
let wasm_out_buf : Ref[Bytes] = { val: b"", }

///|
#export_name("wasm_buf_reset")
pub fn wasm_buf_reset() -> Unit {
  wasm_in_buf.clear()
}

///|
#export_name("wasm_buf_push")
pub fn wasm_buf_push(byte_val : Int32) -> Unit {
  wasm_in_buf.push(byte_val.to_byte())
}

///|
#export_name("wasm_out_len")
pub fn wasm_out_len() -> Int32 {
  wasm_out_buf.val.length()
}

///|
#export_name("wasm_out_at")
pub fn wasm_out_at(idx : Int32) -> Int32 {
  if idx >= 0 && idx < wasm_out_buf.val.length() {
    wasm_out_buf.val[idx].to_int()
  } else {
    0
  }
}

///|
fn read_wasm_input_lines() -> Array[String] {
  let text = @utf8.decode_lossy(Bytes::from_array(wasm_in_buf)[:])
  wasm_in_buf.clear()
  let out : Array[String] = []
  let sb = StringBuilder()
  for ch in text {
    if ch == '\u0000' {
      out.push(sb.to_string())
      sb.reset()
    } else {
      sb.write_char(ch)
    }
  }
  out.push(sb.to_string())
  out
}

///|
fn write_wasm_output(s : String) -> Int32 {
  wasm_out_buf.val = @utf8.encode(s[:])
  wasm_out_buf.val.length()
}

///|
/// `wasm-gc` entry point: reads NUL-separated `input \0 base_iso \0 tz_str \0 seed_key`.
#export_name("wasm_inspect_schedule")
pub fn wasm_inspect_schedule() -> Int32 {
  let parts = read_wasm_input_lines()
  let input = if parts.length() > 0 { parts[0] } else { "" }
  let base_iso = if parts.length() > 1 {
    parts[1]
  } else {
    "2026-12-24T08:30:00"
  }
  let tz_str = if parts.length() > 2 { parts[2] } else { "+08:00" }
  let seed_key = if parts.length() > 3 { parts[3] } else { "playground" }
  write_wasm_output(inspect_schedule(input, base_iso, tz_str, seed_key))
}

///|
/// `wasm-gc` entry point: reads NUL-separated `crontab_text \0 base_iso`.
#export_name("wasm_audit_crontab")
pub fn wasm_audit_crontab() -> Int32 {
  let parts = read_wasm_input_lines()
  let doc = if parts.length() > 0 { parts[0] } else { "" }
  let base_iso = if parts.length() > 1 {
    parts[1]
  } else {
    "2026-12-24T00:00:00"
  }
  write_wasm_output(audit_crontab(doc, base_iso))
}

///|
/// `wasm-gc` entry point: reads `cmd_line` and executes `run_cli_line`.
#export_name("wasm_run_cli_line")
pub fn wasm_run_cli_line() -> Int32 {
  let text = @utf8.decode_lossy(Bytes::from_array(wasm_in_buf)[:])
  wasm_in_buf.clear()
  write_wasm_output(run_cli_line(text))
}

///|
/// Direct JS FFI export (also used as offline `file://` fallback).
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
/// Direct JS FFI export auditing a multi-job crontab over 24 hours.
#export_name("audit_crontab")
pub fn audit_crontab(crontab_text : String, base_iso : String) -> String {
  @cronexpr.audit_crontab_json(crontab_text, base_iso)
}

///|
/// Direct JS FFI export executing a space-separated CLI command line via `run_cli`.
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
