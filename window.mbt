///|
/// An inclusive time range `[start, end]` used for maintenance blackout or deploy freeze windows.
#derive(Eq, Debug)
pub(all) struct TimeWindow {
  label : String
  start : DateTime
  end : DateTime
}

///|
/// Creates a validated `TimeWindow` ensuring `start <= end`.
pub fn TimeWindow::new(
  label : String,
  start : DateTime,
  end : DateTime,
) -> Result[TimeWindow, CronError] {
  if start > end {
    return Err(
      InvalidDateTime(
        "window '\{label}' start (\{start}) is after end (\{end})",
      ),
    )
  }
  Ok({ label, start, end, })
}

///|
/// Returns true if `dt` falls within `[self.start, self.end]`.
pub fn TimeWindow::contains(self : TimeWindow, dt : DateTime) -> Bool {
  dt >= self.start && dt <= self.end
}

///|
/// Returns true if `dt` is blocked by any blackout window in `blackouts`.
pub fn is_in_blackout(dt : DateTime, blackouts : Array[TimeWindow]) -> Bool {
  for w in blackouts {
    if w.contains(dt) {
      return true
    }
  }
  false
}

///|
/// Computes the next trigger strictly after `after` that does NOT fall inside
/// any blackout/freeze window in `blackouts`.
pub fn CronExpr::next_outside_blackouts(
  self : CronExpr,
  after : DateTime,
  blackouts : Array[TimeWindow],
) -> DateTime? {
  let mut cursor = after
  for i = 0; i < 10000; i = i + 1 {
    match self.next(cursor) {
      None => return None
      Some(dt) => {
        let mut jumped = false
        for w in blackouts {
          if w.contains(dt) {
            cursor = w.end
            jumped = true
            break
          }
        }
        if !jumped {
          return Some(dt)
        }
      }
    }
  }
  None
}

///|
/// Computes up to `count` upcoming triggers strictly after `after`,
/// skipping any occurrences that fall inside `blackouts`.
pub fn CronExpr::next_n_outside_blackouts(
  self : CronExpr,
  after : DateTime,
  count : Int32,
  blackouts : Array[TimeWindow],
) -> Array[DateTime] {
  let result : Array[DateTime] = []
  if count <= 0 {
    return result
  }
  let mut cursor = after
  for i = 0; i < count; i = i + 1 {
    match self.next_outside_blackouts(cursor, blackouts) {
      Some(dt) => {
        result.push(dt)
        cursor = dt
      }
      None => break
    }
  }
  result
}
