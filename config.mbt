///|
/// A single parsed job configuration entry from an INI/TOML-style schedule file.
#derive(Eq, Debug)
pub(all) struct JobConfig {
  name : String
  expr : CronExpr
  enabled : Bool
  timezone : TimeZone
  command : String
}

///|
/// Parsed result of a multi-job INI/TOML-style schedule configuration document.
#derive(Eq, Debug)
pub(all) struct JobConfigFile {
  jobs : Array[JobConfig]
  errors : Array[String]
}

///|
fn split_kv_line(line : String) -> (String, String)? {
  let chars = line.to_array()
  let mut eq_idx = -1
  for i = 0; i < chars.length(); i = i + 1 {
    if chars[i] == '=' {
      eq_idx = i
      break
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
  let key = trim_ascii(kb.to_string())
  if key.length() == 0 {
    return None
  }
  Some((key, trim_ascii(vb.to_string())))
}

///|
fn strip_quotes(s : String) -> String {
  let t = trim_ascii(s)
  let chars = t.to_array()
  if chars.length() >= 2 &&
    (
      (chars[0] == '"' && chars[chars.length() - 1] == '"') ||
      (chars[0] == '\'' && chars[chars.length() - 1] == '\'')
    ) {
    let sb = StringBuilder()
    for i = 1; i < chars.length() - 1; i = i + 1 {
      sb.write_char(chars[i])
    }
    sb.to_string()
  } else {
    t
  }
}

///|
/// Parses a lightweight INI/TOML-style multi-job schedule configuration:
/// ```toml
/// [db-backup]
/// cron = "0 2 * * *"
/// enabled = true
/// timezone = "+08:00"
/// command = "/opt/backup.sh"
/// ```
pub fn parse_job_config(content : String) -> JobConfigFile {
  let jobs : Array[JobConfig] = []
  let errors : Array[String] = []
  let lines = split_by_char(content, '\n')
  let mut cur_name = ""
  let mut cur_cron = ""
  let mut cur_enabled = true
  let mut cur_tz = TimeZone::utc()
  let mut cur_cmd = ""
  let mut has_section = false
  let flush_section = fn() {
    if !has_section {
      return
    }
    if cur_cron.length() == 0 {
      errors.push("section [\{cur_name}]: missing required 'cron' key")
      return
    }
    match parse(cur_cron) {
      Ok(expr) =>
        jobs.push({
          name: cur_name,
          expr,
          enabled: cur_enabled,
          timezone: cur_tz,
          command: cur_cmd,
        })
      Err(e) => errors.push("section [\{cur_name}]: invalid cron: \{e}")
    }
  }
  for raw_line in lines {
    let line = trim_ascii(raw_line)
    if line.length() == 0 || line.has_prefix("#") || line.has_prefix(";") {
      continue
    }
    let chars = line.to_array()
    if chars[0] == '[' && chars[chars.length() - 1] == ']' {
      flush_section()
      let sb = StringBuilder()
      for i = 1; i < chars.length() - 1; i = i + 1 {
        sb.write_char(chars[i])
      }
      cur_name = trim_ascii(sb.to_string())
      cur_cron = ""
      cur_enabled = true
      cur_tz = TimeZone::utc()
      cur_cmd = ""
      has_section = true
      continue
    }
    if !has_section {
      errors.push("key-value outside section: '\{line}'")
      continue
    }
    match split_kv_line(line) {
      Some((k, raw_v)) => {
        let key = to_ascii_upper(k)
        let val = strip_quotes(raw_v)
        match key {
          "CRON" | "SCHEDULE" => cur_cron = val
          "ENABLED" => cur_enabled = to_ascii_upper(val) != "FALSE"
          "TIMEZONE" | "TZ" =>
            match TimeZone::parse(val) {
              Ok(tz) => cur_tz = tz
              Err(e) =>
                errors.push("section [\{cur_name}]: invalid timezone: \{e}")
            }
          "COMMAND" | "CMD" => cur_cmd = val
          _ => ()
        }
      }
      None => errors.push("section [\{cur_name}]: malformed line '\{line}'")
    }
  }
  flush_section()
  { jobs, errors, }
}

///|
/// Converts all parsed jobs in this `JobConfigFile` into a `Scheduler`.
pub fn JobConfigFile::to_scheduler(self : JobConfigFile) -> Scheduler {
  let sched = Scheduler::new()
  for j in self.jobs {
    sched.jobs.push({ name: j.name, expr: j.expr, enabled: j.enabled, })
  }
  sched
}
