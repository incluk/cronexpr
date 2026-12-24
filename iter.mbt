///|
/// Stateful forward iterator yielding consecutive Cron trigger times strictly after `cursor`.
pub struct CronIter {
  expr : CronExpr
  mut cursor : DateTime
  mut peeked : DateTime?
  mut has_peeked : Bool
}

///|
/// Creates a forward `CronIter` starting strictly after `start`.
pub fn CronExpr::iter_from(self : CronExpr, start : DateTime) -> CronIter {
  { expr: self, cursor: start, peeked: None, has_peeked: false, }
}

///|
/// Peeks at the next trigger time without advancing the iterator.
pub fn CronIter::peek(self : CronIter) -> DateTime? {
  if !self.has_peeked {
    self.peeked = self.expr.next(self.cursor)
    self.has_peeked = true
  }
  self.peeked
}

///|
/// Advances and returns the next trigger time, or `None` if exhausted.
pub fn CronIter::next(self : CronIter) -> DateTime? {
  let next_dt = if self.has_peeked {
    self.has_peeked = false
    self.peeked
  } else {
    self.expr.next(self.cursor)
  }
  match next_dt {
    Some(dt) => {
      self.cursor = dt
      Some(dt)
    }
    None => None
  }
}

///|
/// Skips up to `n` trigger times and returns the number actually skipped.
pub fn CronIter::skip(self : CronIter, n : Int32) -> Int32 {
  let mut skipped = 0
  for i = 0; i < n; i = i + 1 {
    match self.next() {
      Some(_) => skipped += 1
      None => break
    }
  }
  skipped
}

///|
/// Collects up to `n` upcoming trigger times from the current position.
pub fn CronIter::take(self : CronIter, n : Int32) -> Array[DateTime] {
  let out : Array[DateTime] = []
  if n <= 0 {
    return out
  }
  for i = 0; i < n; i = i + 1 {
    match self.next() {
      Some(dt) => out.push(dt)
      None => break
    }
  }
  out
}

///|
/// Collects upcoming trigger times while `dt <= end` (capped at `limit`).
pub fn CronIter::take_until(
  self : CronIter,
  end : DateTime,
  limit~ : Int32 = 1000,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  while out.length() < limit {
    match self.peek() {
      Some(dt) =>
        if dt <= end {
          let _ = self.next()
          out.push(dt)
        } else {
          break
        }
      None => break
    }
  }
  out
}

///|
/// Stateful reverse iterator yielding consecutive Cron trigger times strictly before `cursor`.
pub struct CronRevIter {
  expr : CronExpr
  mut cursor : DateTime
}

///|
/// Creates a reverse `CronRevIter` moving backward strictly before `start`.
pub fn CronExpr::rev_iter_from(
  self : CronExpr,
  start : DateTime,
) -> CronRevIter {
  { expr: self, cursor: start, }
}

///|
/// Moves backward and returns the previous trigger time, or `None` if exhausted.
pub fn CronRevIter::next(self : CronRevIter) -> DateTime? {
  match self.expr.prev(self.cursor) {
    Some(dt) => {
      self.cursor = dt
      Some(dt)
    }
    None => None
  }
}

///|
/// Collects up to `n` previous trigger times (most recent first).
pub fn CronRevIter::take(self : CronRevIter, n : Int32) -> Array[DateTime] {
  let out : Array[DateTime] = []
  if n <= 0 {
    return out
  }
  for i = 0; i < n; i = i + 1 {
    match self.next() {
      Some(dt) => out.push(dt)
      None => break
    }
  }
  out
}

///|
/// Unified streaming iterator combining a `CronExpr`, optional `HolidayCalendar` + `HolidayPolicy`,
/// and optional maintenance blackout `TimeWindow`s.
pub struct FilteredCronIter {
  expr : CronExpr
  mut cursor : DateTime
  calendar : HolidayCalendar?
  policy : HolidayPolicy
  blackouts : Array[TimeWindow]
}

///|
/// Creates a `FilteredCronIter` that applies holiday and blackout filtering on demand.
pub fn CronExpr::filtered_iter_from(
  self : CronExpr,
  start : DateTime,
  calendar~ : HolidayCalendar? = None,
  policy~ : HolidayPolicy = Skip,
  blackouts~ : Array[TimeWindow] = [],
) -> FilteredCronIter {
  { expr: self, cursor: start, calendar, policy, blackouts, }
}

///|
/// Advances to the next valid trigger time satisfying both calendar and blackout constraints.
pub fn FilteredCronIter::next(self : FilteredCronIter) -> DateTime? {
  for i = 0; i < 10000; i = i + 1 {
    let candidate = match self.calendar {
      Some(cal) => self.expr.next_with_calendar(self.cursor, cal, self.policy)
      None => self.expr.next(self.cursor)
    }
    match candidate {
      None => return None
      Some(dt) => {
        if !is_in_blackout(dt, self.blackouts) {
          self.cursor = dt
          return Some(dt)
        }
        self.cursor = dt
      }
    }
  }
  None
}

///|
/// Collects up to `n` filtered trigger times.
pub fn FilteredCronIter::take(
  self : FilteredCronIter,
  n : Int32,
) -> Array[DateTime] {
  let out : Array[DateTime] = []
  if n <= 0 {
    return out
  }
  for i = 0; i < n; i = i + 1 {
    match self.next() {
      Some(dt) => out.push(dt)
      None => break
    }
  }
  out
}
