///|
/// Jenkins-style Hashed Cron (`H`) expander.
///
/// Supports deterministic hash-based load spreading for CI/CD & distributed pipelines:
/// - `H` -> single deterministic value in `[min, max]`
/// - `H/step` -> deterministic offset in `[min, min + step - 1]` with `/step`
/// - `H(a-b)` -> single deterministic value in `[a, b]`
/// - `H(a-b)/step` -> deterministic offset in `[a, a + step - 1]` up to `b` with `/step`
///
/// Example: `expand_hashed_cron("H/15 H(0-5) * * 1-5", "repo-payments")`

///|
fn fnv1a_range_pick(
  seed_key : String,
  salt : String,
  low : Int32,
  high : Int32,
) -> Int32 {
  if high <= low {
    return low
  }
  let span = (high - low + 1).to_uint64()
  let mut hash : UInt64 = 14695981039346656037UL
  let prime : UInt64 = 1099511628211UL
  for ch in seed_key {
    hash = hash ^ ch.to_int().to_uint64()
    hash = hash * prime
  }
  hash = hash ^ 0x3AUL
  hash = hash * prime
  for ch in salt {
    hash = hash ^ ch.to_int().to_uint64()
    hash = hash * prime
  }
  low + (hash % span).to_int()
}

///|
fn expand_hashed_token(
  field_name : String,
  token : String,
  min : Int32,
  max : Int32,
  seed_key : String,
) -> Result[String, CronError] {
  let upper = to_ascii_upper(token)
  if !upper.has_prefix("H") {
    return Ok(token)
  }
  let slash_parts = split_by_char(upper, '/')
  if slash_parts.length() > 2 {
    return Err(InvalidFieldValue(field_name, token))
  }
  let step : Int32? = if slash_parts.length() == 2 {
    match parse_nonneg_int(slash_parts[1]) {
      Some(s) =>
        if s <= 0 {
          return Err(InvalidStep(field_name, s))
        } else {
          Some(s)
        }
      None => return Err(InvalidFieldValue(field_name, token))
    }
  } else {
    None
  }
  let base = slash_parts[0]
  let (lo, hi) = if base == "H" {
    (min, max)
  } else {
    // Expect H(a-b)
    match strip_prefix_str(base, "H(") {
      None => return Err(InvalidFieldValue(field_name, token))
      Some(rest) =>
        match strip_suffix_char(rest, ')') {
          None => return Err(InvalidFieldValue(field_name, token))
          Some(inner) => {
            let dash = split_by_char(inner, '-')
            if dash.length() != 2 {
              return Err(InvalidFieldValue(field_name, token))
            }
            let a = match parse_nonneg_int(dash[0]) {
              Some(v) => v
              None => return Err(InvalidFieldValue(field_name, token))
            }
            let b = match parse_nonneg_int(dash[1]) {
              Some(v) => v
              None => return Err(InvalidFieldValue(field_name, token))
            }
            if a < min || a > max {
              return Err(OutOfRange(field_name, a, min, max))
            }
            if b < min || b > max {
              return Err(OutOfRange(field_name, b, min, max))
            }
            if a > b {
              return Err(InvalidRange(field_name, a, b))
            }
            (a, b)
          }
        }
    }
  }
  match step {
    None => {
      let picked = fnv1a_range_pick(seed_key, field_name, lo, hi)
      Ok("\{picked}")
    }
    Some(s) => {
      let max_offset = if lo + s - 1 < hi { lo + s - 1 } else { hi }
      let start = fnv1a_range_pick(seed_key, field_name, lo, max_offset)
      Ok("\{start}-\{hi}/\{s}")
    }
  }
}

///|
/// Expands a Jenkins-style Hashed Cron string (5 or 6 fields containing `H`, `H/n`, `H(a-b)`,
/// or `H(a-b)/n`) into a deterministic, concrete `CronExpr` seeded by `seed_key`.
pub fn expand_hashed_cron(
  expr : String,
  seed_key : String,
) -> Result[CronExpr, CronError] {
  let tokens = split_whitespace(expr)
  if tokens.length() == 0 {
    return Err(EmptyExpression)
  }
  if tokens.length() == 1 {
    return parse(expr)
  }
  let specs : Array[(String, Int32, Int32)] = match tokens.length() {
    5 =>
      [
        ("minute", 0, 59),
        ("hour", 0, 23),
        ("day_of_month", 1, 28),
        ("month", 1, 12),
        ("day_of_week", 0, 6),
      ]
    6 =>
      [
        ("second", 0, 59),
        ("minute", 0, 59),
        ("hour", 0, 23),
        ("day_of_month", 1, 28),
        ("month", 1, 12),
        ("day_of_week", 0, 6),
      ]
    n => return Err(InvalidFieldCount(n))
  }
  let resolved : Array[String] = []
  for i = 0; i < tokens.length(); i = i + 1 {
    let (fname, lo, hi) = specs[i]
    let comma_items = split_by_char(tokens[i], ',')
    let out_items : Array[String] = []
    for item in comma_items {
      match expand_hashed_token(fname, item, lo, hi, seed_key) {
        Ok(s) => out_items.push(s)
        Err(e) => return Err(e)
      }
    }
    resolved.push(join_strings(out_items, ","))
  }
  parse(join_strings(resolved, " "))
}
