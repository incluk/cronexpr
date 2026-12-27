///|
/// Algebraic AST node representing a single syntactic item inside a Cron field.
#derive(Eq, Debug)
pub(all) enum FieldExpr {
  /// `*` unrestricted wildcard
  Wildcard
  /// `?` Quartz no-specific-value wildcard
  NoSpecific
  /// Single integer literal (e.g. `5`, or normalized `MON` -> `1`, `JAN` -> `1`)
  Literal(Int32)
  /// Inclusive range `start-end` (e.g. `9-17`)
  Range(Int32, Int32)
  /// Stepped expression `base/step` (e.g. `*/15`, `9-17/2`, `5/10`)
  Step(FieldExpr, Int32)
  /// `L` last day of month
  LastDay
  /// `L-n` `n` days before last day of month
  LastDayMinus(Int32)
  /// `LW` last weekday of month
  LastWeekday
  /// `nW` nearest weekday to day `n`
  NearestWeekdayNode(Int32)
  /// `dL` last occurrence of weekday `d` in month
  LastDow(Int32)
  /// `d#n` `n`-th occurrence of weekday `d` in month
  NthDow(Int32, Int32)
}

///|
/// Parsed AST for one Cron field (a comma-separated union of `FieldExpr` nodes).
#derive(Eq, Debug)
pub(all) struct FieldAst {
  field_name : String
  min : Int32
  max : Int32
  nodes : Array[FieldExpr]
}

///|
/// Complete syntactic AST of a 5-, 6-, or 7-field Cron expression.
#derive(Eq, Debug)
pub(all) struct CronAst {
  has_seconds : Bool
  second : FieldAst?
  minute : FieldAst
  hour : FieldAst
  day_of_month : FieldAst
  month : FieldAst
  day_of_week : FieldAst
  year : FieldAst?
}

///|
/// Renders a `FieldExpr` as an S-expression for compiler diagnostics and snapshot testing.
pub fn FieldExpr::to_sexpr(self : FieldExpr) -> String {
  match self {
    Wildcard => "*"
    NoSpecific => "?"
    Literal(v) => "\{v}"
    Range(a, b) => "(range \{a} \{b})"
    Step(base, s) => "(step \{base.to_sexpr()} \{s})"
    LastDay => "(last-day)"
    LastDayMinus(n) => "(last-day-minus \{n})"
    LastWeekday => "(last-weekday)"
    NearestWeekdayNode(d) => "(nearest-weekday \{d})"
    LastDow(d) => "(last-dow \{d})"
    NthDow(d, n) => "(nth-dow \{d} \{n})"
  }
}

///|
/// Renders a `FieldExpr` back into standard Cron surface syntax.
pub fn FieldExpr::pretty_print(self : FieldExpr) -> String {
  match self {
    Wildcard => "*"
    NoSpecific => "?"
    Literal(v) => "\{v}"
    Range(a, b) => "\{a}-\{b}"
    Step(base, s) => "\{base.pretty_print()}/\{s}"
    LastDay => "L"
    LastDayMinus(n) => "L-\{n}"
    LastWeekday => "LW"
    NearestWeekdayNode(d) => "\{d}W"
    LastDow(d) => "\{d}L"
    NthDow(d, n) => "\{d}#\{n}"
  }
}

///|
/// Renders a `FieldAst` as an S-expression `(field <name> ...)`.
pub fn FieldAst::to_sexpr(self : FieldAst) -> String {
  let items = self.nodes.map(fn(n) { n.to_sexpr() })
  "(\{self.field_name} " + join_strings(items, " ") + ")"
}

///|
/// Renders a `FieldAst` into Cron field syntax.
pub fn FieldAst::pretty_print(self : FieldAst) -> String {
  join_strings(self.nodes.map(fn(n) { n.pretty_print() }), ",")
}

///|
/// Renders the full `CronAst` as a Lisp-style S-expression tree.
pub fn CronAst::to_sexpr(self : CronAst) -> String {
  let parts : Array[String] = []
  match self.second {
    Some(sf) => parts.push(sf.to_sexpr())
    None => ()
  }
  parts.push(self.minute.to_sexpr())
  parts.push(self.hour.to_sexpr())
  parts.push(self.day_of_month.to_sexpr())
  parts.push(self.month.to_sexpr())
  parts.push(self.day_of_week.to_sexpr())
  match self.year {
    Some(yf) => parts.push(yf.to_sexpr())
    None => ()
  }
  "(cron " + join_strings(parts, " ") + ")"
}

///|
/// Pretty-prints the `CronAst` back into normalized Cron string syntax.
pub fn CronAst::pretty_print(self : CronAst) -> String {
  let parts : Array[String] = []
  match self.second {
    Some(sf) => parts.push(sf.pretty_print())
    None => ()
  }
  parts.push(self.minute.pretty_print())
  parts.push(self.hour.pretty_print())
  parts.push(self.day_of_month.pretty_print())
  parts.push(self.month.pretty_print())
  parts.push(self.day_of_week.pretty_print())
  match self.year {
    Some(yf) => parts.push(yf.pretty_print())
    None => ()
  }
  join_strings(parts, " ")
}

///|
fn parse_field_ast_item(
  field_name : String,
  item : String,
  min : Int32,
  max : Int32,
  allow_month_alias : Bool,
  allow_dow_alias : Bool,
  allow_dom_special : Bool,
) -> Result[FieldExpr, CronError] {
  if item.length() == 0 {
    return Err(InvalidFieldValue(field_name, item))
  }
  if allow_dom_special {
    match try_parse_dom_special(field_name, item) {
      Ok(Some(rule)) =>
        return match rule {
          LastDayOfMonth => Ok(LastDay)
          LastDayOffset(n) => Ok(LastDayMinus(n))
          LastWeekdayOfMonth => Ok(LastWeekday)
          NearestWeekday(d) => Ok(NearestWeekdayNode(d))
          _ => Err(InvalidFieldValue(field_name, item))
        }
      Ok(None) => ()
      Err(e) => return Err(e)
    }
  }
  if allow_dow_alias {
    match try_parse_dow_special(field_name, item) {
      Ok(Some(rule)) =>
        return match rule {
          LastDowOfMonth(d) => Ok(LastDow(d))
          NthDowOfMonth(d, n) => Ok(NthDow(d, n))
          _ => Err(InvalidFieldValue(field_name, item))
        }
      Ok(None) => ()
      Err(e) => return Err(e)
    }
  }
  let slash_parts = split_by_char(item, '/')
  if slash_parts.length() > 2 {
    return Err(InvalidFieldValue(field_name, item))
  }
  let base_str = slash_parts[0]
  let base_node : FieldExpr = if base_str == "*" {
    Wildcard
  } else if base_str == "?" {
    NoSpecific
  } else {
    let dash_parts = split_by_char(base_str, '-')
    if dash_parts.length() > 2 {
      return Err(InvalidFieldValue(field_name, item))
    } else if dash_parts.length() == 2 {
      let s_val = match
        parse_atom(
          field_name,
          dash_parts[0],
          min,
          max,
          allow_month_alias,
          allow_dow_alias,
        ) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let e_raw = dash_parts[1]
      let e_val = if allow_dow_alias && e_raw == "7" {
        7
      } else {
        match
          parse_atom(
            field_name, e_raw, min, max, allow_month_alias, allow_dow_alias,
          ) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
      }
      if s_val > e_val {
        return Err(InvalidRange(field_name, s_val, e_val))
      }
      Range(s_val, e_val)
    } else {
      match
        parse_atom(
          field_name, base_str, min, max, allow_month_alias, allow_dow_alias,
        ) {
        Ok(v) => Literal(v)
        Err(e) => return Err(e)
      }
    }
  }
  if slash_parts.length() == 2 {
    match parse_nonneg_int(slash_parts[1]) {
      None => Err(InvalidFieldValue(field_name, item))
      Some(step) =>
        if step <= 0 {
          Err(InvalidStep(field_name, step))
        } else {
          Ok(Step(base_node, step))
        }
    }
  } else {
    Ok(base_node)
  }
}

///|
fn parse_field_ast(
  field_name : String,
  raw : String,
  min : Int32,
  max : Int32,
  allow_month_alias : Bool,
  allow_dow_alias : Bool,
  allow_dom_special : Bool,
) -> Result[FieldAst, CronError] {
  if raw.length() == 0 {
    return Err(InvalidFieldValue(field_name, raw))
  }
  let nodes : Array[FieldExpr] = []
  for item in split_by_char(raw, ',') {
    match
      parse_field_ast_item(
        field_name, item, min, max, allow_month_alias, allow_dow_alias, allow_dom_special,
      ) {
      Ok(n) => nodes.push(n)
      Err(e) => return Err(e)
    }
  }
  Ok({ field_name, min, max, nodes, })
}

///|
/// Parses a 5-, 6-, or 7-field Cron string (or `@macro`) into a syntactic `CronAst`,
/// returning a column-accurate `DiagnosticSpan` on any lexical or range error.
pub fn parse_ast(
  expr : String,
  source_name~ : String = "expression",
  line~ : Int32 = 1,
) -> Result[CronAst, DiagnosticSpan] {
  let make_span = fn(err : CronError) -> DiagnosticSpan {
    let (cs, ce) = locate_error_columns(expr, err)
    {
      source_name,
      line,
      col_start: cs,
      col_end: ce,
      source_line: expr,
      error: err,
    }
  }
  let tokens = split_whitespace(expr)
  if tokens.length() == 0 {
    return Err(make_span(EmptyExpression))
  }
  let normalized = if tokens.length() == 1 {
    split_whitespace(expand_macro(tokens[0]))
  } else {
    tokens
  }
  let (has_seconds, has_year) = match normalized.length() {
    5 => (false, false)
    6 => (true, false)
    7 => (true, true)
    n => return Err(make_span(InvalidFieldCount(n)))
  }
  let off = if has_seconds { 1 } else { 0 }
  let second : FieldAst? = if has_seconds {
    match parse_field_ast("second", normalized[0], 0, 59, false, false, false) {
      Ok(f) => Some(f)
      Err(e) => return Err(make_span(e))
    }
  } else {
    None
  }
  let minute = match
    parse_field_ast("minute", normalized[off], 0, 59, false, false, false) {
    Ok(f) => f
    Err(e) => return Err(make_span(e))
  }
  let hour = match
    parse_field_ast("hour", normalized[off + 1], 0, 23, false, false, false) {
    Ok(f) => f
    Err(e) => return Err(make_span(e))
  }
  let day_of_month = match
    parse_field_ast(
      "day_of_month",
      normalized[off + 2],
      1,
      31,
      false,
      false,
      true,
    ) {
    Ok(f) => f
    Err(e) => return Err(make_span(e))
  }
  let month = match
    parse_field_ast("month", normalized[off + 3], 1, 12, true, false, false) {
    Ok(f) => f
    Err(e) => return Err(make_span(e))
  }
  let day_of_week = match
    parse_field_ast(
      "day_of_week",
      normalized[off + 4],
      0,
      6,
      false,
      true,
      false,
    ) {
    Ok(f) => f
    Err(e) => return Err(make_span(e))
  }
  let year : FieldAst? = if has_year {
    match
      parse_field_ast("year", normalized[6], 1970, 2999, false, false, false) {
      Ok(f) => Some(f)
      Err(e) => return Err(make_span(e))
    }
  } else {
    None
  }
  Ok({
    has_seconds,
    second,
    minute,
    hour,
    day_of_month,
    month,
    day_of_week,
    year,
  })
}

///|
fn fold_field_node(node : FieldExpr, min : Int32, max : Int32) -> FieldExpr {
  match node {
    Range(a, b) =>
      if a == b {
        Literal(a)
      } else if a == min && b == max {
        Wildcard
      } else {
        Range(a, b)
      }
    Step(inner, step) => {
      let folded_inner = fold_field_node(inner, min, max)
      if step == 1 {
        match folded_inner {
          Literal(v) => if v == min { Wildcard } else { Range(v, max) }
          other => other
        }
      } else {
        Step(folded_inner, step)
      }
    }
    other => other
  }
}

///|
/// Runs an algebraic constant-folding & range-coalescing optimization pass over a `FieldAst`:
/// - Folds `Range(a, a)` -> `Literal(a)` and `Range(min, max)` -> `Wildcard`
/// - Folds `Step(x, 1)` -> `x` (or `Range(v, max)` for `v/1`)
/// - Coalesces overlapping or adjacent `Literal` and `Range` intervals (e.g. `1-5,4-8,9` -> `1-9`)
/// - Short-circuits to `[Wildcard]` if any node covers the entire domain.
pub fn FieldAst::fold_constants(self : FieldAst) -> FieldAst {
  let intervals : Array[(Int32, Int32)] = []
  let others : Array[FieldExpr] = []
  for raw_n in self.nodes {
    let n = fold_field_node(raw_n, self.min, self.max)
    match n {
      Wildcard =>
        return {
          field_name: self.field_name,
          min: self.min,
          max: self.max,
          nodes: [Wildcard],
        }
      NoSpecific =>
        return {
          field_name: self.field_name,
          min: self.min,
          max: self.max,
          nodes: [NoSpecific],
        }
      Literal(v) => intervals.push((v, v))
      Range(a, b) =>
        if self.field_name == "day_of_week" && b == 7 {
          intervals.push((0, 0))
          if a <= 6 {
            intervals.push((a, 6))
          }
        } else {
          intervals.push((a, b))
        }
      other => if !others.contains(other) { others.push(other) }
    }
  }
  intervals.sort_by(fn(x, y) {
    if x.0 != y.0 {
      x.0.compare(y.0)
    } else {
      x.1.compare(y.1)
    }
  })
  let merged : Array[(Int32, Int32)] = []
  for iv in intervals {
    if merged.length() == 0 {
      merged.push(iv)
    } else {
      let last_idx = merged.length() - 1
      let prev = merged[last_idx]
      if iv.0 <= prev.1 + 1 {
        let new_end = if iv.1 > prev.1 { iv.1 } else { prev.1 }
        merged[last_idx] = (prev.0, new_end)
      } else {
        merged.push(iv)
      }
    }
  }
  if merged.length() == 1 &&
    merged[0].0 == self.min &&
    merged[0].1 == self.max &&
    others.length() == 0 {
    return {
      field_name: self.field_name,
      min: self.min,
      max: self.max,
      nodes: [Wildcard],
    }
  }
  let out_nodes : Array[FieldExpr] = []
  for iv in merged {
    if iv.0 == iv.1 {
      out_nodes.push(Literal(iv.0))
    } else {
      out_nodes.push(Range(iv.0, iv.1))
    }
  }
  for o in others {
    out_nodes.push(o)
  }
  {
    field_name: self.field_name,
    min: self.min,
    max: self.max,
    nodes: out_nodes,
  }
}

///|
/// Runs algebraic constant folding and interval coalescing across all fields of this `CronAst`.
pub fn CronAst::fold_constants(self : CronAst) -> CronAst {
  {
    has_seconds: self.has_seconds,
    second: self.second.map(fn(f) { f.fold_constants() }),
    minute: self.minute.fold_constants(),
    hour: self.hour.fold_constants(),
    day_of_month: self.day_of_month.fold_constants(),
    month: self.month.fold_constants(),
    day_of_week: self.day_of_week.fold_constants(),
    year: self.year.map(fn(f) { f.fold_constants() }),
  }
}

///|
/// Compiles this `CronAst` into a bitmask-accelerated `CronExpr`.
pub fn CronAst::compile(self : CronAst) -> Result[CronExpr, CronError] {
  parse(self.pretty_print())
}
