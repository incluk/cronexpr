///|
fn sanitize_k8s_name(raw : String, fallback_idx : Int32) -> String {
  let sb = StringBuilder()
  let mut last_dash = true
  for ch in raw {
    if ch >= 'a' && ch <= 'z' {
      sb.write_char(ch)
      last_dash = false
    } else if ch >= 'A' && ch <= 'Z' {
      let lower = (ch.to_int() + 32).to_char()
      match lower {
        Some(c) => sb.write_char(c)
        None => ()
      }
      last_dash = false
    } else if ch >= '0' && ch <= '9' {
      sb.write_char(ch)
      last_dash = false
    } else if !last_dash {
      sb.write_char('-')
      last_dash = true
    }
  }
  let res = sb.to_string()
  let trimmed = match strip_suffix_char(res, '-') {
    Some(s) => s
    None => res
  }
  if trimmed.length() == 0 {
    "cronjob-\{fallback_idx}"
  } else {
    trimmed
  }
}

///|
/// Batch-migrates a legacy Unix `crontab` file into ready-to-deploy Kubernetes
/// `batch/v1 CronJob` YAML manifests.
/// Returns `(yaml_manifests, warnings_or_errors)`.
pub fn migrate_crontab_to_k8s(
  crontab_content : String,
  default_image : String,
) -> (Array[String], Array[String]) {
  let cf = parse_crontab(crontab_content)
  let manifests : Array[String] = []
  let warnings : Array[String] = []
  for err in cf.errors {
    warnings.push("line \{err.line_number}: \{err.reason}")
  }
  for i = 0; i < cf.entries.length(); i = i + 1 {
    let e = cf.entries[i]
    let base_name = if e.comment.length() > 0 {
      e.comment
    } else {
      "job-\{e.line_number}"
    }
    let k8s_name = sanitize_k8s_name(base_name, i + 1)
    let cmd_args = ["/bin/sh", "-c", e.command]
    match e.schedule.to_k8s_cronjob_yaml(k8s_name, default_image, cmd_args) {
      Ok(yaml) => manifests.push(yaml)
      Err(err) => warnings.push("line \{e.line_number} (\{k8s_name}): \{err}")
    }
  }
  (manifests, warnings)
}
