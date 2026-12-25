///|
/// Exports a `Scheduler` execution timeline as RFC 4180 CSV (`timestamp,job_name`).
pub fn export_timeline_csv(events : Array[ScheduledEvent]) -> String {
  let sb = StringBuilder()
  sb.write_string("timestamp,job_name\n")
  for ev in events {
    sb.write_string("\{ev.at},\{ev.job_name}\n")
  }
  sb.to_string()
}

///|
/// Exports a `Scheduler` execution timeline as a GitHub-Flavored Markdown table.
pub fn export_timeline_markdown(events : Array[ScheduledEvent]) -> String {
  let sb = StringBuilder()
  sb.write_string("| # | Timestamp | Job |\n")
  sb.write_string("| --- | --- | --- |\n")
  for i = 0; i < events.length(); i = i + 1 {
    let ev = events[i]
    sb.write_string("| \{i + 1} | `\{ev.at}` | `\{ev.job_name}` |\n")
  }
  sb.to_string()
}

///|
/// Exports a `Scheduler` execution timeline as newline-delimited JSON (NDJSON)
/// suitable for log ingestion pipelines (ELK / ClickHouse / BigQuery).
pub fn export_timeline_ndjson(events : Array[ScheduledEvent]) -> String {
  let sb = StringBuilder()
  for ev in events {
    let ts = "\{ev.at}"
    sb.write_string(
      "{\"timestamp\":\{json_escape(ts)},\"job\":\{json_escape(ev.job_name)}}\n",
    )
  }
  sb.to_string()
}

///|
/// Serializes a `MisfireReport` to a structured JSON object string.
pub fn MisfireReport::to_json(self : MisfireReport) -> String {
  let missed_items = self.missed_triggers.map(fn(d) { json_escape(d.format()) })
  let action_items = self.action_triggers.map(fn(d) { json_escape(d.format()) })
  let next_s = match self.next_regular_run {
    Some(d) => json_escape(d.format())
    None => "null"
  }
  "{\"last_run\":\{json_escape(self.last_run.format())},\"now\":\{json_escape(self.now.format())},\"missed_count\":\{self.missed_triggers.length()},\"skipped_count\":\{self.skipped_count},\"missed_triggers\":[" +
  join_strings(missed_items, ",") +
  "],\"action_triggers\":[" +
  join_strings(action_items, ",") +
  "],\"next_regular_run\":\{next_s}}"
}
