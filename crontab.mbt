///|
/// A single parsed job entry from a Unix crontab file.
#derive(Eq, Debug)
pub(all) struct CrontabEntry {
  line_number : Int32
  schedule : CronExpr
  command : String
  comment : String
}

///|
/// A per-line parse error recorded while parsing a crontab file.
#derive(Eq, Debug)
pub(all) struct CrontabParseError {
  line_number : Int32
  raw_line : String
  reason : String
}

///|
/// Parsed representation of a full Unix crontab file (env vars, entries, and non-fatal errors).
#derive(Eq, Debug)
pub(all) struct CrontabFile {
  env_vars : Array[(String, String)]
  entries : Array[CrontabEntry]
  errors : Array[CrontabParseError]
}

///|
fn trim_ascii(s : String) -> String {
  let chars = s.to_array()
  let mut start = 0
  let mut end = chars.length()
  while start < end &&
        (
          chars[start] == ' ' ||
          chars[start] == '\t' ||
          chars[start] == '\r' ||
          chars[start] == '\n'
        ) {
    start += 1
  }
  while end > start &&
        (
          chars[end - 1] == ' ' ||
          chars[end - 1] == '\t' ||
          chars[end - 1] == '\r' ||
          chars[end - 1] == '\n'
        ) {
    end -= 1
  }
  let sb = StringBuilder()
  for i = start; i < end; i = i + 1 {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
fn split_env_assignment(line : String) -> (String, String)? {
  let chars = line.to_array()
  let mut eq_idx = -1
  for i = 0; i < chars.length(); i = i + 1 {
    let ch = chars[i]
    if ch == '=' {
      eq_idx = i
      break
    }
    if !((ch >= 'A' && ch <= 'Z') ||
      (ch >= 'a' && ch <= 'z') ||
      (ch >= '0' && ch <= '9') ||
      ch == '_') {
      return None
    }
  }
  if eq_idx <= 0 {
    return None
  }
  let kb = StringBuilder()
  for i = 0; i < eq_idx; i = i + 1 {
    kb.write_char(chars[i])
  }
  let vb = StringBuilder()
  for i = eq_idx + 1; i < chars.length(); i = i + 1 {
    vb.write_char(chars[i])
  }
  Some((kb.to_string(), trim_ascii(vb.to_string())))
}

///|
fn join_slice(tokens : Array[String], start : Int32) -> String {
  let sb = StringBuilder()
  for i = start; i < tokens.length(); i = i + 1 {
    if i > start {
      sb.write_char(' ')
    }
    sb.write_string(tokens[i])
  }
  sb.to_string()
}

///|
/// Parses a full Unix crontab file string (`crontab -l` format).
/// Supports `#` comments, `KEY=VALUE` environment variables, `@macro cmd`, and 5-field `m h dom mon dow cmd`.
/// Collects per-line errors without aborting so callers can audit broken crontab files.
pub fn parse_crontab(content : String) -> CrontabFile {
  let env_vars : Array[(String, String)] = []
  let entries : Array[CrontabEntry] = []
  let errors : Array[CrontabParseError] = []
  let lines = split_by_char(content, '\n')
  let mut pending_comment = ""
  for idx = 0; idx < lines.length(); idx = idx + 1 {
    let line_no = idx + 1
    let trimmed = trim_ascii(lines[idx])
    if trimmed.length() == 0 {
      pending_comment = ""
      continue
    }
    if trimmed.has_prefix("#") {
      let body = match strip_prefix_str(trimmed, "#") {
        Some(rest) => trim_ascii(rest)
        None => ""
      }
      pending_comment = body
      continue
    }
    match split_env_assignment(trimmed) {
      Some(pair) => {
        env_vars.push(pair)
        pending_comment = ""
        continue
      }
      None => ()
    }
    let tokens = split_whitespace(trimmed)
    if tokens.length() >= 2 && tokens[0].has_prefix("@") {
      match parse(tokens[0]) {
        Ok(expr) => {
          entries.push({
            line_number: line_no,
            schedule: expr,
            command: join_slice(tokens, 1),
            comment: pending_comment,
          })
          pending_comment = ""
        }
        Err(e) => {
          errors.push({
            line_number: line_no,
            raw_line: trimmed,
            reason: "\{e}",
          })
          pending_comment = ""
        }
      }
    } else if tokens.length() >= 6 {
      let expr_str = "\{tokens[0]} \{tokens[1]} \{tokens[2]} \{tokens[3]} \{tokens[4]}"
      match parse(expr_str) {
        Ok(expr) => {
          entries.push({
            line_number: line_no,
            schedule: expr,
            command: join_slice(tokens, 5),
            comment: pending_comment,
          })
          pending_comment = ""
        }
        Err(e) => {
          errors.push({
            line_number: line_no,
            raw_line: trimmed,
            reason: "\{e}",
          })
          pending_comment = ""
        }
      }
    } else {
      errors.push({
        line_number: line_no,
        raw_line: trimmed,
        reason: "expected '@macro <command>' or '<5 cron fields> <command>'",
      })
      pending_comment = ""
    }
  }
  { env_vars, entries, errors, }
}

///|
/// Converts all valid entries in this `CrontabFile` into a `Scheduler`
/// for immediate timeline simulation and conflict detection.
pub fn CrontabFile::to_scheduler(self : CrontabFile) -> Scheduler {
  let sched = Scheduler::new()
  for i = 0; i < self.entries.length(); i = i + 1 {
    let e = self.entries[i]
    let job_name = if e.comment.length() > 0 {
      "\{e.comment} (L\{e.line_number})"
    } else {
      "line-\{e.line_number}: \{e.command}"
    }
    sched.jobs.push({ name: job_name, expr: e.schedule, enabled: true, })
  }
  sched
}

///|
/// Serializes this `CrontabFile` back into clean, normalized crontab format.
pub fn CrontabFile::format(self : CrontabFile) -> String {
  let sb = StringBuilder()
  for pair in self.env_vars {
    let (k, v) = pair
    sb.write_string("\{k}=\{v}\n")
  }
  if self.env_vars.length() > 0 && self.entries.length() > 0 {
    sb.write_char('\n')
  }
  for e in self.entries {
    if e.comment.length() > 0 {
      sb.write_string("# \{e.comment}\n")
    }
    sb.write_string("\{e.schedule.to_canonical_string()} \{e.command}\n")
  }
  sb.to_string()
}
