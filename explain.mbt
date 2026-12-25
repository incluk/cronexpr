///|
/// Detailed explanation for a single field inside a `CronExpr`.
#derive(Eq, Debug)
pub(all) struct FieldExplanation {
  field_name : String
  raw : String
  canonical : String
  is_wildcard : Bool
  matched_count : Int32
  special_count : Int32
}

///|
/// Structured field-by-field explanation of a `CronExpr` for IDE tooltips,
/// web inspectors, and terminal debugging tables.
#derive(Eq, Debug)
pub(all) struct CronExplanation {
  raw : String
  canonical : String
  has_seconds : Bool
  has_year : Bool
  summary_zh : String
  summary_en : String
  health_score : Int32
  fields : Array[FieldExplanation]
}

///|
fn explain_field(name : String, f : CronField) -> FieldExplanation {
  {
    field_name: name,
    raw: f.raw,
    canonical: f.to_canonical_string(),
    is_wildcard: f.is_wildcard,
    matched_count: f.values.length(),
    special_count: f.specials.length(),
  }
}

///|
/// Produces a structured field-by-field `CronExplanation` of this `CronExpr`.
pub fn CronExpr::explain(self : CronExpr) -> CronExplanation {
  let fields : Array[FieldExplanation] = []
  if self.has_seconds {
    fields.push(explain_field("second", self.second))
  }
  fields.push(explain_field("minute", self.minute))
  fields.push(explain_field("hour", self.hour))
  fields.push(explain_field("day_of_month", self.day_of_month))
  fields.push(explain_field("month", self.month))
  fields.push(explain_field("day_of_week", self.day_of_week))
  match self.year {
    Some(yf) => fields.push(explain_field("year", yf))
    None => ()
  }
  {
    raw: self.raw,
    canonical: self.to_canonical_string(),
    has_seconds: self.has_seconds,
    has_year: self.has_year(),
    summary_zh: self.describe_zh(),
    summary_en: self.describe_en(),
    health_score: self.health_score(),
    fields,
  }
}

///|
fn pad_right(s : String, width : Int32) -> String {
  let len = s.length()
  if len >= width {
    return s
  }
  let sb = StringBuilder()
  sb.write_string(s)
  for i = len; i < width; i = i + 1 {
    sb.write_char(' ')
  }
  sb.to_string()
}

///|
/// Renders a clean ASCII table breakdown of all fields in this `CronExplanation`.
pub fn CronExplanation::render_table(self : CronExplanation) -> String {
  let sb = StringBuilder()
  sb.write_string("Expression : \{self.raw} (canonical: \{self.canonical})\n")
  sb.write_string("Summary ZH : \{self.summary_zh}\n")
  sb.write_string("Summary EN : \{self.summary_en}\n")
  sb.write_string("Health     : \{self.health_score}/100\n")
  sb.write_string("----------------------------------------------------\n")
  sb.write_string("Field         | Raw        | Canonical  | Values/Spec\n")
  sb.write_string("----------------------------------------------------\n")
  for f in self.fields {
    let fname = pad_right(f.field_name, 13)
    let fraw = pad_right(f.raw, 10)
    let fcan = pad_right(f.canonical, 10)
    sb.write_string(
      "\{fname} | \{fraw} | \{fcan} | \{f.matched_count}v / \{f.special_count}s\n",
    )
  }
  sb.to_string()
}
