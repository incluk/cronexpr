///|
test "bench: parse 5-field, Quartz, and 7-field expressions" (b : @bench.T) {
  b.bench(fn() {
    let _ = parse("*/15 9-17 * * MON-FRI")
    let _ = parse("0 10 ? * MON#2")
    let _ = parse("0 0 12 1 1 ? 2028-2030")
  })
}

///|
test "bench: bitmask next_n 100 weekday triggers" (b : @bench.T) {
  let expr = match parse("*/15 9-17 * * MON-FRI") {
    Ok(e) => e
    Err(_) => abort("parse failed")
  }
  let base = match DateTime::new(2026, 12, 24, 8, 0) {
    Ok(d) => d
    Err(_) => abort("dt failed")
  }
  b.bench(fn() {
    let runs = expr.next_n(base, 100)
    b.keep(runs.length())
  })
}

///|
test "bench: O(1) DOM leap-year search (0 0 29 2 *)" (b : @bench.T) {
  let expr = match parse("0 0 29 2 *") {
    Ok(e) => e
    Err(_) => abort("parse failed")
  }
  let base = match DateTime::new(2026, 1, 1, 0, 0) {
    Ok(d) => d
    Err(_) => abort("dt failed")
  }
  b.bench(fn() {
    let runs = expr.next_n(base, 10)
    b.keep(runs.length())
  })
}

///|
test "bench: multi-job Scheduler 24h conflict detection" (b : @bench.T) {
  let sched = Scheduler::new()
  let _ = sched.add_job("backup", "0 2 * * *")
  let _ = sched.add_job("rotate", "0 */2 * * *")
  let _ = sched.add_job("metrics", "*/15 * * * *")
  let _ = sched.add_job("sync", "30 * * * *")
  let s = match DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(_) => abort("dt failed")
  }
  let e = match DateTime::new(2026, 12, 24, 23, 59) {
    Ok(d) => d
    Err(_) => abort("dt failed")
  }
  b.bench(fn() {
    let c = sched.detect_conflicts(s, e)
    b.keep(c.length())
  })
}
