///|
/// Composable schedule algebra supporting Union (OR), Intersection (AND),
/// and Difference (EXCEPT) over multiple `CronExpr` schedules.
///
/// Enables complex business rules impossible in a single Cron expression, such as:
/// "Every 15 minutes during weekday business hours EXCEPT Friday afternoons."
pub enum CompositeSchedule {
  Single(CronExpr)
  Union(Array[CompositeSchedule])
  Intersection(CompositeSchedule, CompositeSchedule)
  Difference(CompositeSchedule, CompositeSchedule)
}

///|
/// Wraps a single `CronExpr` into a `CompositeSchedule`.
pub fn CompositeSchedule::single(expr : CronExpr) -> CompositeSchedule {
  Single(expr)
}

///|
/// Creates a union (`a OR b OR ...`) of multiple `CronExpr` schedules.
pub fn CompositeSchedule::union_exprs(
  exprs : Array[CronExpr],
) -> CompositeSchedule {
  Union(exprs.map(fn(e) { Single(e) }))
}

///|
/// Creates an intersection (`a AND b`) that triggers only when both schedules match.
pub fn CompositeSchedule::intersection(
  a : CompositeSchedule,
  b : CompositeSchedule,
) -> CompositeSchedule {
  Intersection(a, b)
}

///|
/// Creates a difference (`base EXCEPT excluded`) that triggers on `base`
/// whenever `excluded` does NOT match.
pub fn CompositeSchedule::difference(
  base : CompositeSchedule,
  excluded : CompositeSchedule,
) -> CompositeSchedule {
  Difference(base, excluded)
}

///|
/// Returns true if `dt` matches this composite schedule.
pub fn CompositeSchedule::matches(
  self : CompositeSchedule,
  dt : DateTime,
) -> Bool {
  match self {
    Single(e) => e.matches(dt)
    Union(items) => {
      for item in items {
        if item.matches(dt) {
          return true
        }
      }
      false
    }
    Intersection(a, b) => a.matches(dt) && b.matches(dt)
    Difference(base, excl) => base.matches(dt) && !excl.matches(dt)
  }
}

///|
/// Computes the next trigger `DateTime` strictly after `after`.
pub fn CompositeSchedule::next(
  self : CompositeSchedule,
  after : DateTime,
) -> DateTime? {
  match self {
    Single(e) => e.next(after)
    Union(items) => {
      let mut earliest : DateTime? = None
      for item in items {
        match item.next(after) {
          Some(dt) =>
            match earliest {
              None => earliest = Some(dt)
              Some(best) => if dt < best { earliest = Some(dt) }
            }
          None => ()
        }
      }
      earliest
    }
    Intersection(a, b) => {
      let mut cursor = after
      for i = 0; i < 10000; i = i + 1 {
        let next_a = match a.next(cursor) {
          Some(dt) => dt
          None => return None
        }
        if b.matches(next_a) {
          return Some(next_a)
        }
        let next_b = match b.next(cursor) {
          Some(dt) => dt
          None => return None
        }
        if a.matches(next_b) {
          return Some(next_b)
        }
        // Jump cursor to the earlier of the two (minus 1 second) or max - 1s
        let target = if next_a > next_b { next_a } else { next_b }
        match target.sub_second() {
          Some(prev_s) => cursor = if prev_s > cursor { prev_s } else { target }
          None => cursor = target
        }
      }
      None
    }
    Difference(base, excl) => {
      let mut cursor = after
      for i = 0; i < 10000; i = i + 1 {
        match base.next(cursor) {
          None => return None
          Some(dt) =>
            if !excl.matches(dt) {
              return Some(dt)
            } else {
              cursor = dt
            }
        }
      }
      None
    }
  }
}

///|
/// Computes up to `count` upcoming triggers strictly after `after`.
pub fn CompositeSchedule::next_n(
  self : CompositeSchedule,
  after : DateTime,
  count : Int32,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  if count <= 0 {
    return out
  }
  let mut cursor = after
  for i = 0; i < count; i = i + 1 {
    match self.next(cursor) {
      Some(dt) => {
        out.push(dt)
        cursor = dt
      }
      None => break
    }
  }
  out
}

///|
/// Collects all trigger times in `[start, end]` up to `limit`.
pub fn CompositeSchedule::between(
  self : CompositeSchedule,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 1000,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  if limit <= 0 || start > end {
    return out
  }
  if self.matches(start) {
    out.push(start)
  }
  let mut cursor = start
  while out.length() < limit {
    match self.next(cursor) {
      Some(dt) => {
        if dt > end {
          break
        }
        out.push(dt)
        cursor = dt
      }
      None => break
    }
  }
  out
}
