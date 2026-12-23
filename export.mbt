///|
fn json_escape(s : String) -> String {
  let sb = StringBuilder()
  sb.write_char('"')
  for ch in s {
    match ch {
      '"' => sb.write_string("\\\"")
      '\\' => sb.write_string("\\\\")
      '\n' => sb.write_string("\\n")
      '\r' => sb.write_string("\\r")
      '\t' => sb.write_string("\\t")
      _ => sb.write_char(ch)
    }
  }
  sb.write_char('"')
  sb.to_string()
}

///|
/// Serializes a `LintDiagnostic` to a JSON object string (zero external dependencies).
pub fn LintDiagnostic::to_json(self : LintDiagnostic) -> String {
  let sev = "\{self.severity}"
  "{\"code\":\{json_escape(self.code)},\"severity\":\{json_escape(sev)},\"message\":\{json_escape(self.message)},\"suggestion\":\{json_escape(self.suggestion)}}"
}

///|
/// Serializes `LoadStats` to a JSON object string for APIs or Wasm/JS dashboards.
pub fn LoadStats::to_json(self : LoadStats) -> String {
  let hist_items = self.hourly_distribution.map(fn(v) { "\{v}" })
  let hist_json = "[" + join_strings(hist_items, ",") + "]"
  "{\"total_runs\":\{self.total_runs},\"min_gap_seconds\":\{self.min_gap_seconds},\"max_gap_seconds\":\{self.max_gap_seconds},\"avg_gap_seconds\":\{self.avg_gap_seconds},\"busiest_hour\":\{self.busiest_hour},\"busiest_hour_runs\":\{self.busiest_hour_runs},\"hourly_distribution\":\{hist_json}}"
}

///|
/// Serializes a `CronExpr` summary (canonical form, flags, bilingual descriptions,
/// health score, and lint diagnostics) to a JSON object string.
pub fn CronExpr::to_json(self : CronExpr) -> String {
  let diags = self.lint().map(fn(d) { d.to_json() })
  let diags_json = "[" + join_strings(diags, ",") + "]"
  "{\"raw\":\{json_escape(self.raw)},\"canonical\":\{json_escape(self.to_canonical_string())},\"has_seconds\":\{self.has_seconds},\"has_year\":\{self.has_year()},\"describe_zh\":\{json_escape(self.describe_zh())},\"describe_en\":\{json_escape(self.describe_en())},\"health_score\":\{self.health_score()},\"diagnostics\":\{diags_json}}"
}
