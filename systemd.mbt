///|
fn systemd_dow_name(d : Int32) -> String {
  match d {
    0 => "Sun"
    1 => "Mon"
    2 => "Tue"
    3 => "Wed"
    4 => "Thu"
    5 => "Fri"
    6 => "Sat"
    _ => "\{d}"
  }
}

///|
fn format_systemd_num_field(field : CronField, width : Int32) -> String {
  if field.is_wildcard {
    return "*"
  }
  let full_len = field.max - field.min + 1
  if field.values.length() == full_len {
    return "*"
  }
  match detect_uniform_step(field.values, field.min, field.max) {
    Some(step) => {
      let base = if width == 2 { pad2(field.min) } else { "\{field.min}" }
      return "\{base}/\{step}"
    }
    None => ()
  }
  let parts : Array[String] = []
  let vals = field.values
  let n = vals.length()
  let mut i = 0
  while i < n {
    let start = vals[i]
    let mut end = start
    while i + 1 < n && vals[i + 1] == end + 1 {
      i += 1
      end = vals[i]
    }
    let s_str = if width == 2 { pad2(start) } else { "\{start}" }
    let e_str = if width == 2 { pad2(end) } else { "\{end}" }
    if end - start >= 2 {
      parts.push("\{s_str}..\{e_str}")
    } else if end == start + 1 {
      parts.push(s_str)
      parts.push(e_str)
    } else {
      parts.push(s_str)
    }
    i += 1
  }
  join_strings(parts, ",")
}

///|
fn format_systemd_dow(field : CronField) -> String {
  if field.is_wildcard {
    return ""
  }
  let vals = field.values
  if is_contiguous(vals) && vals.length() >= 3 {
    return "\{systemd_dow_name(vals[0])}..\{systemd_dow_name(vals[vals.length() - 1])} "
  }
  let names = vals.map(systemd_dow_name)
  join_strings(names, ",") + " "
}

///|
/// Converts a standard `CronExpr` into a Linux `systemd.timer` `OnCalendar=` specification
/// (e.g. `0 9 * * 1-5` -> `Mon..Fri *-*-* 09:00:00`).
/// Returns `Err` if Quartz special modifiers (`L`/`W`/`#`) are present.
pub fn CronExpr::to_systemd_on_calendar(
  self : CronExpr,
) -> Result[String, CronError] {
  if self.day_of_month.specials.length() > 0 ||
    self.day_of_week.specials.length() > 0 {
    return Err(
      InvalidFieldValue(
        "systemd", "Quartz modifiers (L/W/#) cannot be directly mapped to systemd OnCalendar",
      ),
    )
  }
  let dow_prefix = format_systemd_dow(self.day_of_week)
  let yr = match self.year {
    Some(y) => format_systemd_num_field(y, 4)
    None => "*"
  }
  let mo = format_systemd_num_field(self.month, 2)
  let dom = format_systemd_num_field(self.day_of_month, 2)
  let hr = format_systemd_num_field(self.hour, 2)
  let min = format_systemd_num_field(self.minute, 2)
  let sec = format_systemd_num_field(self.second, 2)
  Ok("\{dow_prefix}\{yr}-\{mo}-\{dom} \{hr}:\{min}:\{sec}")
}

///|
/// Generates a ready-to-apply Kubernetes `batch/v1 CronJob` YAML manifest
/// using the validated 5-field POSIX schedule of this `CronExpr`.
pub fn CronExpr::to_k8s_cronjob_yaml(
  self : CronExpr,
  name : String,
  image : String,
  command : Array[String],
) -> Result[String, CronError] {
  let sched = match self.to_dialect(Posix5) {
    Ok(s) => s
    Err(e) => return Err(e)
  }
  let cmd_items = command.map(json_escape)
  let cmd_list = "[" + join_strings(cmd_items, ", ") + "]"
  let sb = StringBuilder()
  sb.write_string("apiVersion: batch/v1\n")
  sb.write_string("kind: CronJob\n")
  sb.write_string("metadata:\n")
  sb.write_string("  name: \{name}\n")
  sb.write_string("spec:\n")
  sb.write_string("  schedule: \"\{sched}\"\n")
  sb.write_string("  jobTemplate:\n")
  sb.write_string("    spec:\n")
  sb.write_string("      template:\n")
  sb.write_string("        spec:\n")
  sb.write_string("          restartPolicy: OnFailure\n")
  sb.write_string("          containers:\n")
  sb.write_string("            - name: \{name}\n")
  sb.write_string("              image: \{image}\n")
  sb.write_string("              command: \{cmd_list}\n")
  Ok(sb.to_string())
}
