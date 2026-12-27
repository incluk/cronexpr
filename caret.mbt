///|
/// Compiler-style source-span diagnostic with 1-based line, column range,
/// and numbered caret (`^~~~`) snippet rendering.
#derive(Eq, Debug)
pub(all) struct DiagnosticSpan {
  source_name : String
  line : Int32
  col_start : Int32
  col_end : Int32
  source_line : String
  error : CronError
}

///|
/// Renders a `rustc`/`moonc`-style numbered source snippet with underline carets (`^`).
pub fn DiagnosticSpan::render_caret(self : DiagnosticSpan) -> String {
  let line_s = "\{self.line}"
  let pad_sb = StringBuilder()
  for i = 0; i < line_s.length(); i = i + 1 {
    pad_sb.write_char(' ')
  }
  let gutter_pad = pad_sb.to_string()
  let caret_sb = StringBuilder()
  let cs = if self.col_start >= 1 { self.col_start } else { 1 }
  let ce = if self.col_end >= cs { self.col_end } else { cs }
  for i = 1; i < cs; i = i + 1 {
    caret_sb.write_char(' ')
  }
  let width = ce - cs + 1
  caret_sb.write_char('^')
  for i = 1; i < width; i = i + 1 {
    caret_sb.write_char('~')
  }
  let sb = StringBuilder()
  sb.write_string("error: \{self.error}\n")
  sb.write_string("  --> \{self.source_name}:\{self.line}:\{cs}\n")
  sb.write_string("   \{gutter_pad}|\n")
  sb.write_string(" \{line_s} | \{self.source_line}\n")
  sb.write_string("   \{gutter_pad}| \{caret_sb.to_string()} here")
  sb.to_string()
}

///|
pub impl Show for DiagnosticSpan with fn output(self, logger) {
  logger.write_string(self.render_caret())
}

///|
/// Splits whitespace tokens while recording 1-based `(token, col_start, col_end)` spans.
fn lex_whitespace_spans(line : String) -> Array[(String, Int32, Int32)] {
  let out : Array[(String, Int32, Int32)] = []
  let sb = StringBuilder()
  let mut in_tok = false
  let mut tok_start = 1
  let mut col = 1
  for ch in line {
    if ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n' {
      if in_tok {
        out.push((sb.to_string(), tok_start, col - 1))
        sb.reset()
        in_tok = false
      }
    } else {
      if !in_tok {
        tok_start = col
        in_tok = true
      }
      sb.write_char(ch)
    }
    col += 1
  }
  if in_tok {
    out.push((sb.to_string(), tok_start, col - 1))
  }
  out
}

///|
fn field_name_to_token_index(field_name : String, token_count : Int32) -> Int32 {
  let has_sec = token_count >= 6
  let off = if has_sec { 1 } else { 0 }
  match field_name {
    "second" => 0
    "minute" => off
    "hour" => off + 1
    "day_of_month" => off + 2
    "month" => off + 3
    "day_of_week" => off + 4
    "year" => 6
    _ => 0
  }
}

///|
fn locate_error_columns(raw_line : String, err : CronError) -> (Int32, Int32) {
  let spans = lex_whitespace_spans(raw_line)
  if spans.length() == 0 {
    return (1, 1)
  }
  let target_field = match err {
    InvalidFieldValue(f, _) => Some(f)
    OutOfRange(f, _, _, _) => Some(f)
    InvalidStep(f, _) => Some(f)
    InvalidRange(f, _, _) => Some(f)
    _ => None
  }
  match target_field {
    Some(fname) => {
      let idx = field_name_to_token_index(fname, spans.length())
      if idx >= 0 && idx < spans.length() {
        let (_, cs, ce) = spans[idx]
        return (cs, ce)
      }
    }
    None => ()
  }
  let (_, first_s, _) = spans[0]
  let (_, _, last_e) = spans[spans.length() - 1]
  (first_s, last_e)
}

///|
/// Parses a Cron expression and, on failure, returns a source-located `DiagnosticSpan`
/// pinpointing the exact offending token column with a `render_caret()` snippet.
pub fn parse_with_span(
  expr : String,
  source_name~ : String = "expression",
  line~ : Int32 = 1,
) -> Result[CronExpr, DiagnosticSpan] {
  match parse(expr) {
    Ok(e) => Ok(e)
    Err(err) => {
      let (cs, ce) = locate_error_columns(expr, err)
      Err({
        source_name,
        line,
        col_start: cs,
        col_end: ce,
        source_line: expr,
        error: err,
      })
    }
  }
}

///|
/// Audits a multi-line Unix `crontab` file and returns compiler-style numbered caret
/// diagnostics for every invalid line.
pub fn lint_crontab_with_carets(
  content : String,
  source_name~ : String = "crontab",
) -> Array[DiagnosticSpan] {
  let diags : Array[DiagnosticSpan] = []
  let lines = split_by_char(content, '\n')
  for idx = 0; idx < lines.length(); idx = idx + 1 {
    let line_no = idx + 1
    let raw_line = lines[idx]
    let trimmed = trim_ascii(raw_line)
    if trimmed.length() == 0 || trimmed.has_prefix("#") {
      continue
    }
    if split_env_assignment(trimmed) is Some(_) {
      continue
    }
    let spans = lex_whitespace_spans(raw_line)
    if spans.length() >= 2 && spans[0].0.has_prefix("@") {
      let (tok, cs, ce) = spans[0]
      match parse(tok) {
        Ok(_) => ()
        Err(err) =>
          diags.push({
            source_name,
            line: line_no,
            col_start: cs,
            col_end: ce,
            source_line: raw_line,
            error: err,
          })
      }
    } else if spans.length() >= 6 {
      let expr_str = "\{spans[0].0} \{spans[1].0} \{spans[2].0} \{spans[3].0} \{spans[4].0}"
      match parse(expr_str) {
        Ok(_) => ()
        Err(err) => {
          let target_field = match err {
            InvalidFieldValue(f, _) => Some(f)
            OutOfRange(f, _, _, _) => Some(f)
            InvalidStep(f, _) => Some(f)
            InvalidRange(f, _, _) => Some(f)
            _ => None
          }
          let (cs, ce) = match target_field {
            Some(fname) => {
              let fidx = field_name_to_token_index(fname, 5)
              if fidx >= 0 && fidx < 5 {
                (spans[fidx].1, spans[fidx].2)
              } else {
                (spans[0].1, spans[4].2)
              }
            }
            None => (spans[0].1, spans[4].2)
          }
          diags.push({
            source_name,
            line: line_no,
            col_start: cs,
            col_end: ce,
            source_line: raw_line,
            error: err,
          })
        }
      }
    } else {
      let (cs, ce) = if spans.length() > 0 {
        (spans[0].1, spans[spans.length() - 1].2)
      } else {
        (1, 1)
      }
      diags.push({
        source_name,
        line: line_no,
        col_start: cs,
        col_end: ce,
        source_line: raw_line,
        error: InvalidFieldCount(spans.length()),
      })
    }
  }
  diags
}
