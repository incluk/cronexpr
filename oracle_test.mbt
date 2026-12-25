///|
/// Differential brute-force minute-by-minute oracle verifying that `next()` and `prev()`
/// with O(1) bitset and DOM/DOW jump optimizations produce the EXACT same sequence
/// as naive minute-by-minute scanning with `matches(dt)` across month/year/leap boundaries.
test "differential oracle: next and prev match brute-force minute scan across boundaries" {
  let expressions = [
    "0 9 * * MON-FRI", "30 23 31 * *", "15 8,20 1,15 * *", "0 12 * * 0,6", "45 6 15 * 1",
    "0 23 L * *", "0 18 LW * *", "0 10 1W * *", "0 10 31W * *", "0 17 ? * FRIL",
    "0 10 ? * MON#2", "0 0 29 2 *",
  ]
  // Window crossing year boundary + Feb in leap year 2028: 2028-01-28 00:00 .. 2028-03-05 00:00
  let win_start = match @cronexpr.DateTime::new(2028, 1, 28, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let win_end = match @cronexpr.DateTime::new(2028, 3, 5, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let start_ts = win_start.to_unix_seconds()
  let end_ts = win_end.to_unix_seconds()
  for raw in expressions {
    let expr = match @cronexpr.parse(raw) {
      Ok(e) => e
      Err(err) => fail("parse failed for '\{raw}': \{err}")
    }
    // Brute-force scan every 60 seconds in [win_start, win_end]
    let expected : Array[@cronexpr.DateTime] = []
    let mut ts = start_ts
    while ts <= end_ts {
      match @cronexpr.DateTime::from_unix_seconds(ts) {
        Ok(dt) => if expr.matches(dt) { expected.push(dt) }
        Err(_) => ()
      }
      ts += 60L
    }
    // Fast next() engine via between()
    let fast_forward = expr.between(win_start, win_end, limit=5000)
    assert_eq(fast_forward, expected)

    // Fast prev() engine backwards from win_end + 1s
    let after_end = match win_end.add_second() {
      Some(d) => d
      None => fail("overflow")
    }
    let fast_backward : Array[@cronexpr.DateTime] = []
    let mut cur = after_end
    while true {
      match expr.prev(cur) {
        Some(dt) =>
          if dt >= win_start {
            fast_backward.push(dt)
            cur = dt
          } else {
            break
          }
        None => break
      }
    }
    let reversed_expected : Array[@cronexpr.DateTime] = []
    let mut idx = expected.length() - 1
    while idx >= 0 {
      reversed_expected.push(expected[idx])
      idx -= 1
    }
    assert_eq(fast_backward, reversed_expected)
  }
}
