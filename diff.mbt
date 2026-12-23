///|
/// Field-level difference between two `CronExpr` values.
#derive(Eq, Debug)
pub(all) struct FieldDiff {
  field_name : String
  before : String
  after : String
}

///|
pub impl Show for FieldDiff with fn output(self, logger) {
  logger.write_string("\{self.field_name}: '\{self.before}' -> '\{self.after}'")
}

///|
/// Structured diff between an old and a new `CronExpr`.
#derive(Eq, Debug)
pub(all) struct CronDiff {
  is_equivalent : Bool
  before_canonical : String
  after_canonical : String
  changed_fields : Array[FieldDiff]
}

///|
/// Compares `self` (before) against `other` (after) field by field.
pub fn CronExpr::diff(self : CronExpr, other : CronExpr) -> CronDiff {
  let changed : Array[FieldDiff] = []
  let pairs = [
    ("second", self.second, other.second),
    ("minute", self.minute, other.minute),
    ("hour", self.hour, other.hour),
    ("day_of_month", self.day_of_month, other.day_of_month),
    ("month", self.month, other.month),
    ("day_of_week", self.day_of_week, other.day_of_week),
  ]
  for item in pairs {
    let (name, fa, fb) = item
    if !field_semantically_equal(fa, fb) {
      changed.push({
        field_name: name,
        before: fa.to_canonical_string(),
        after: fb.to_canonical_string(),
      })
    }
  }
  let y_before = match self.year {
    Some(y) => y.to_canonical_string()
    None => "*"
  }
  let y_after = match other.year {
    Some(y) => y.to_canonical_string()
    None => "*"
  }
  if y_before != y_after {
    changed.push({ field_name: "year", before: y_before, after: y_after, })
  }
  {
    is_equivalent: changed.length() == 0,
    before_canonical: self.to_canonical_string(),
    after_canonical: other.to_canonical_string(),
    changed_fields: changed,
  }
}

///|
/// Returns a concise English summary of the diff.
pub fn CronDiff::summary_en(self : CronDiff) -> String {
  if self.is_equivalent {
    return "No semantic change (\{self.before_canonical})"
  }
  let items = self.changed_fields.map(fn(f) { "\{f}" })
  "Changed \{self.changed_fields.length()} field(s): " +
  join_strings(items, "; ")
}

///|
/// Returns a concise Chinese summary of the diff.
pub fn CronDiff::summary_zh(self : CronDiff) -> String {
  if self.is_equivalent {
    return "语义无变化（\{self.before_canonical}）"
  }
  let items = self.changed_fields.map(fn(f) { "\{f}" })
  "变更了 \{self.changed_fields.length()} 个字段：" +
  join_strings(items, "；")
}

///|
/// Computes trigger timestamps in `[start, end]` that were added and removed
/// when migrating from `self` to `other`: returns `(added, removed)`.
pub fn CronExpr::trigger_delta(
  self : CronExpr,
  other : CronExpr,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 2000,
) -> (Array[DateTime], Array[DateTime]) {
  let old_runs = self.between(start, end, limit~)
  let new_runs = other.between(start, end, limit~)
  let added : Array[DateTime] = []
  let removed : Array[DateTime] = []
  let mut i = 0
  let mut j = 0
  while i < old_runs.length() && j < new_runs.length() {
    let cmp = Compare::compare(old_runs[i], new_runs[j])
    if cmp == 0 {
      i += 1
      j += 1
    } else if cmp < 0 {
      removed.push(old_runs[i])
      i += 1
    } else {
      added.push(new_runs[j])
      j += 1
    }
  }
  while i < old_runs.length() {
    removed.push(old_runs[i])
    i += 1
  }
  while j < new_runs.length() {
    added.push(new_runs[j])
    j += 1
  }
  (added, removed)
}
