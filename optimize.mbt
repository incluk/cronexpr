///|
/// Report returned by `CronExpr::optimize` describing simplifications applied.
#derive(Eq, Debug)
pub(all) struct OptimizationReport {
  original : String
  optimized : String
  changed : Bool
  notes : Array[String]
}

///|
/// Simplifies and normalizes a `CronExpr` into its cleanest equivalent representation:
/// - Compresses verbose lists into ranges/steps (`0,15,30,45` -> `*/15`)
/// - Normalizes full-range fields (`0-59/1` -> `*`)
/// - Drops redundant leading `0` seconds field when representable as 5-field POSIX
/// - Optionally replaces exact macro matches with readable `@` macros (`prefer_macros=true`).
pub fn CronExpr::optimize(
  self : CronExpr,
  prefer_macros~ : Bool = false,
) -> OptimizationReport {
  let notes : Array[String] = []
  let mut candidate = self.to_canonical_string()
  if self.has_seconds && self.year is None {
    match self.to_five_field_string() {
      Some(five) => {
        candidate = five
        notes.push(
          "dropped redundant leading '0' seconds field (6-field -> 5-field)",
        )
      }
      None => ()
    }
  }
  if prefer_macros {
    match self.suggest_macro() {
      Some(m) => {
        candidate = m
        notes.push("replaced verbose expression with readable macro '\{m}'")
      }
      None => ()
    }
  }
  let orig = trim_ascii(self.raw)
  if orig != candidate && notes.length() == 0 {
    notes.push("normalized ranges, steps, or aliases into canonical form")
  }
  { original: orig, optimized: candidate, changed: orig != candidate, notes, }
}
