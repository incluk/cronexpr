///|
test "parse standard 5-field, 6-field, macros, and Quartz extensions" {
  assert_true(@cronexpr.is_valid("* * * * *"))
  assert_true(@cronexpr.is_valid("0 9 * * 1-5"))
  assert_true(@cronexpr.is_valid("*/15 8-18 * * MON-FRI"))
  assert_true(@cronexpr.is_valid("0 0 1 JAN,APR,JUL,OCT *"))
  assert_true(@cronexpr.is_valid("*/10 * * * * *"))
  assert_true(@cronexpr.is_valid("@daily"))
  assert_true(@cronexpr.is_valid("@weekly"))
  assert_true(@cronexpr.is_valid("@hourly"))
  assert_true(@cronexpr.is_valid("@monthly"))
  assert_true(@cronexpr.is_valid("@yearly"))
  assert_true(@cronexpr.is_valid("0 0 L * *"))
  assert_true(@cronexpr.is_valid("0 0 L-2 * *"))
  assert_true(@cronexpr.is_valid("0 9 LW * *"))
  assert_true(@cronexpr.is_valid("0 9 15W * *"))
  assert_true(@cronexpr.is_valid("0 10 * * 5L"))
  assert_true(@cronexpr.is_valid("0 10 * * FRIL"))
  assert_true(@cronexpr.is_valid("0 10 * * 1#2"))
  assert_true(@cronexpr.is_valid("0 10 ? * MON#2"))
  match @cronexpr.parse("*/30 * * * * *") {
    Ok(expr) => assert_true(expr.has_seconds())
    Err(e) => fail("unexpected error: \{e}")
  }
  match @cronexpr.parse("0 9 * * 1-5") {
    Ok(expr) => assert_false(expr.has_seconds())
    Err(e) => fail("unexpected error: \{e}")
  }
}

///|
test "parse error diagnostics" {
  assert_eq(@cronexpr.parse("   "), Err(@cronexpr.EmptyExpression))
  assert_eq(@cronexpr.parse("* * *"), Err(@cronexpr.InvalidFieldCount(3)))
  assert_eq(
    @cronexpr.parse("60 * * * *"),
    Err(@cronexpr.OutOfRange("minute", 60, 0, 59)),
  )
  assert_eq(
    @cronexpr.parse("0 24 * * *"),
    Err(@cronexpr.OutOfRange("hour", 24, 0, 23)),
  )
  assert_eq(
    @cronexpr.parse("*/0 * * * *"),
    Err(@cronexpr.InvalidStep("minute", 0)),
  )
  assert_eq(
    @cronexpr.parse("0 18-9 * * *"),
    Err(@cronexpr.InvalidRange("hour", 18, 9)),
  )
  assert_eq(
    @cronexpr.parse("abc * * * *"),
    Err(@cronexpr.InvalidFieldValue("minute", "abc")),
  )
  assert_eq(
    @cronexpr.parse("0 10 * * 1#6"),
    Err(@cronexpr.OutOfRange("day_of_week", 6, 1, 5)),
  )
  assert_eq(
    @cronexpr.parse("0 10 32W * *"),
    Err(@cronexpr.OutOfRange("day_of_month", 32, 1, 31)),
  )
}

///|
test "datetime validation, day of week, and unix timestamp roundtrip" {
  assert_true(@cronexpr.is_leap_year(2024))
  assert_false(@cronexpr.is_leap_year(2026))
  assert_false(@cronexpr.is_leap_year(2100))
  assert_true(@cronexpr.is_leap_year(2000))
  assert_eq(@cronexpr.days_in_month(2024, 2), 29)
  assert_eq(@cronexpr.days_in_month(2026, 2), 28)
  assert_true(@cronexpr.DateTime::new(2026, 2, 29, 0, 0) is Err(_))
  let epoch = match @cronexpr.DateTime::new(1970, 1, 1, 0, 0, second=0) {
    Ok(dt) => dt
    Err(e) => fail("\{e}")
  }
  assert_eq(epoch.to_unix_seconds(), 0L)
  assert_eq(@cronexpr.DateTime::from_unix_seconds(0L), Ok(epoch))
  let dt = match @cronexpr.DateTime::new(2026, 12, 23, 21, 30, second=5) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(dt.format(), "2026-12-23 21:30:05")
  // 2026-12-23 is Wednesday (3)
  assert_eq(dt.day_of_week(), 3)
  let ts = dt.to_unix_seconds()
  assert_eq(@cronexpr.DateTime::from_unix_seconds(ts), Ok(dt))
  // Leap day roundtrip
  let leap = match @cronexpr.DateTime::new(2028, 2, 29, 12, 0, second=0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  assert_eq(
    @cronexpr.DateTime::from_unix_seconds(leap.to_unix_seconds()),
    Ok(leap),
  )
}

///|
test "matches and next trigger for weekday morning job" {
  let expr = match @cronexpr.parse("0 9 * * MON-FRI") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  let fri_before = match
    @cronexpr.DateTime::new(2026, 12, 25, 8, 59, second=59) {
    Ok(dt) => dt
    Err(err) => fail("\{err}")
  }
  let fri_exact = match @cronexpr.DateTime::new(2026, 12, 25, 9, 0, second=0) {
    Ok(dt) => dt
    Err(err) => fail("\{err}")
  }
  assert_false(expr.matches(fri_before))
  assert_true(expr.matches(fri_exact))
  assert_eq(expr.next(fri_before), Some(fri_exact))
  let mon = match @cronexpr.DateTime::new(2026, 12, 28, 9, 0, second=0) {
    Ok(dt) => dt
    Err(err) => fail("\{err}")
  }
  assert_eq(expr.next(fri_exact), Some(mon))
}

///|
test "next_n and prev_n roundtrip symmetry" {
  let expr = match @cronexpr.parse("*/15 9-10 * * *") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 23, 8, 50) {
    Ok(dt) => dt
    Err(err) => fail("\{err}")
  }
  let upcoming = expr.next_n(start, 5)
  assert_eq(upcoming.length(), 5)
  assert_eq(upcoming[0].format(), "2026-12-23 09:00:00")
  assert_eq(upcoming[4].format(), "2026-12-23 10:00:00")
  let past = expr.prev_n(upcoming[4], 4)
  assert_eq(past.length(), 4)
  assert_eq(past[0], upcoming[3])
  assert_eq(past[1], upcoming[2])
  assert_eq(past[2], upcoming[1])
  assert_eq(past[3], upcoming[0])
}

///|
test "6-field second-level scheduling" {
  let expr = match @cronexpr.parse("0/20 * * * * *") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 23, 23, 59, second=35) {
    Ok(dt) => dt
    Err(err) => fail("\{err}")
  }
  let times = expr.next_n(start, 3)
  assert_eq(times[0].format(), "2026-12-23 23:59:40")
  assert_eq(times[1].format(), "2026-12-24 00:00:00")
  assert_eq(times[2].format(), "2026-12-24 00:00:20")
}

///|
test "leap day scheduling and impossible date" {
  let leap_expr = match @cronexpr.parse("0 0 29 2 *") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  let start = match @cronexpr.DateTime::new(2026, 1, 1, 0, 0) {
    Ok(dt) => dt
    Err(err) => fail("\{err}")
  }
  match leap_expr.next(start) {
    Some(dt) => assert_eq(dt.format(), "2028-02-29 00:00:00")
    None => fail("expected 2028-02-29")
  }
  let impossible = match @cronexpr.parse("0 0 30 2 *") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  assert_eq(impossible.next(start), None)
}

///|
test "DOM and DOW union semantics" {
  let expr = match @cronexpr.parse("0 9 15 * 1") {
    Ok(e) => e
    Err(err) => fail("\{err}")
  }
  let start = match @cronexpr.DateTime::new(2026, 12, 14, 0, 0) {
    Ok(dt) => dt
    Err(err) => fail("\{err}")
  }
  let times = expr.next_n(start, 2)
  assert_eq(times[0].format(), "2026-12-14 09:00:00")
  assert_eq(times[1].format(), "2026-12-15 09:00:00")
}

///|
test "Quartz L, L-n, LW, nW day-of-month rules" {
  let start = match @cronexpr.DateTime::new(2027, 1, 1, 0, 0) {
    Ok(dt) => dt
    Err(e) => fail("\{e}")
  }
  // L: last day of month (Jan 31, Feb 28 in 2027, Mar 31, Apr 30)
  let last_day = match @cronexpr.parse("0 23 L * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let l_runs = last_day.next_n(start, 4)
  assert_eq(l_runs[0].format(), "2027-01-31 23:00:00")
  assert_eq(l_runs[1].format(), "2027-02-28 23:00:00")
  assert_eq(l_runs[2].format(), "2027-03-31 23:00:00")
  assert_eq(l_runs[3].format(), "2027-04-30 23:00:00")

  // LW: last weekday of Jan 2027 (Jan 31 is Sunday -> Jan 29 Friday)
  let last_wd = match @cronexpr.parse("0 18 LW * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  match last_wd.next(start) {
    Some(dt) => assert_eq(dt.format(), "2027-01-29 18:00:00")
    None => fail("expected 2027-01-29")
  }

  // 15W in Feb 2027: Feb 15 2027 is Monday -> Feb 15
  // 1W in May 2027: May 1 2027 is Saturday -> nearest weekday in May is May 3 (Monday)
  let first_w = match @cronexpr.parse("0 9 1W 5 *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  match first_w.next(start) {
    Some(dt) => assert_eq(dt.format(), "2027-05-03 09:00:00")
    None => fail("expected 2027-05-03")
  }

  // L-2 in Feb 2027 (28 - 2 = 26)
  let l_minus_2 = match @cronexpr.parse("0 12 L-2 2 *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  match l_minus_2.next(start) {
    Some(dt) => assert_eq(dt.format(), "2027-02-26 12:00:00")
    None => fail("expected 2027-02-26")
  }
}

///|
test "Quartz dL and d#n day-of-week rules" {
  let start = match @cronexpr.DateTime::new(2027, 1, 1, 0, 0) {
    Ok(dt) => dt
    Err(e) => fail("\{e}")
  }
  // Last Friday of each month: Jan 2027 -> Jan 29, Feb 2027 -> Feb 26
  let last_fri = match @cronexpr.parse("0 17 ? * FRIL") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let runs = last_fri.next_n(start, 2)
  assert_eq(runs[0].format(), "2027-01-29 17:00:00")
  assert_eq(runs[1].format(), "2027-02-26 17:00:00")

  // 2nd Monday of Jan 2027: Jan 4 is 1st Mon, Jan 11 is 2nd Mon
  let second_mon = match @cronexpr.parse("0 10 ? * MON#2") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  match second_mon.next(start) {
    Some(dt) => assert_eq(dt.format(), "2027-01-11 10:00:00")
    None => fail("expected 2027-01-11")
  }
}

///|
test "TimeZone parsing, conversion, and zoned scheduling" {
  let utc = @cronexpr.TimeZone::utc()
  let cst = match @cronexpr.TimeZone::parse("+08:00") {
    Ok(tz) => tz
    Err(e) => fail("\{e}")
  }
  let est = match @cronexpr.TimeZone::parse("EST") {
    Ok(tz) => tz
    Err(e) => fail("\{e}")
  }
  let ist = match @cronexpr.TimeZone::parse("UTC+5:30") {
    Ok(tz) => tz
    Err(e) => fail("\{e}")
  }
  assert_eq(utc.format(), "Z")
  assert_eq(cst.format(), "+08:00")
  assert_eq(est.format(), "-05:00")
  assert_eq(ist.format(), "+05:30")
  assert_true(@cronexpr.TimeZone::parse("INVALID") is Err(_))
  assert_true(@cronexpr.TimeZone::parse("+15:00") is Err(_))

  // Schedule 09:00 in +08:00, convert to UTC (01:00) and EST (previous day 20:00)
  let base_dt = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let base_zdt = @cronexpr.ZonedDateTime::new(base_dt, cst)
  let expr = match @cronexpr.parse("0 9 * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let next_cst = match expr.next_in_tz(base_zdt) {
    Some(z) => z
    None => fail("expected trigger")
  }
  assert_eq(next_cst.format(), "2026-12-24T09:00:00+08:00")
  match next_cst.with_tz(utc) {
    Ok(z_utc) => assert_eq(z_utc.format(), "2026-12-24T01:00:00Z")
    Err(e) => fail("\{e}")
  }
  match next_cst.with_tz(est) {
    Ok(z_est) => assert_eq(z_est.format(), "2026-12-23T20:00:00-05:00")
    Err(e) => fail("\{e}")
  }
}

///|
test "between range query, time_until_next, and avg_interval_seconds" {
  let expr = match @cronexpr.parse("*/30 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  let s = match @cronexpr.DateTime::new(2026, 12, 23, 10, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let e = match @cronexpr.DateTime::new(2026, 12, 23, 12, 0) {
    Ok(d) => d
    Err(err) => fail("\{err}")
  }
  // Inclusive: 10:00, 10:30, 11:00, 11:30, 12:00 => 5 runs
  assert_eq(expr.count_between(s, e), 5)
  assert_eq(expr.time_until_next(s), Some(1800L))
  assert_eq(expr.avg_interval_seconds(s, samples=6), Some(1800L))
}

///|
test "multi-job Scheduler timeline, next_due, and conflict detection" {
  let sched = @cronexpr.Scheduler::new()
  assert_eq(sched.add_job("db-backup", "0 2 * * *"), Ok(()))
  assert_eq(sched.add_job("log-rotate", "0 */2 * * *"), Ok(()))
  assert_eq(sched.add_job("metrics", "*/30 * * * *"), Ok(()))
  // Duplicate name rejected
  assert_eq(
    sched.add_job("db-backup", "0 3 * * *"),
    Err(@cronexpr.DuplicateJob("db-backup")),
  )
  assert_eq(sched.job_count(), 3)
  let start = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let end = match @cronexpr.DateTime::new(2026, 12, 24, 3, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  // At 02:00, all 3 jobs collide!
  let conflicts = sched.detect_conflicts(start, end)
  assert_true(conflicts.length() >= 2)
  let mut found_three_way = false
  for c in conflicts {
    if c.at.format() == "2026-12-24 02:00:00" && c.jobs.length() == 3 {
      found_three_way = true
    }
  }
  assert_true(found_three_way)
  // Disable metrics and check next_due after 01:30 -> should be 02:00 with 2 jobs
  assert_true(sched.set_enabled("metrics", false))
  let after = match @cronexpr.DateTime::new(2026, 12, 24, 1, 30) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let due = sched.next_due(after)
  assert_eq(due.length(), 2)
  assert_eq(due[0].at.format(), "2026-12-24 02:00:00")
  assert_true(sched.remove_job("log-rotate"))
  assert_eq(sched.job_count(), 2)
}

///|
test "fluent CronBuilder construction and roundtrip" {
  let b1 = @cronexpr.CronBuilder::new().at_time(9, 30).weekdays()
  assert_eq(b1.to_cron_string(), "30 9 * * 1-5")
  match b1.build() {
    Ok(expr) => assert_eq(expr.describe_zh(), "每周一至周五 09:30 执行")
    Err(e) => fail("\{e}")
  }
  let b2 = @cronexpr.CronBuilder::new().at_time(23, 55).on_last_day_of_month()
  assert_eq(b2.to_cron_string(), "55 23 L * *")
  assert_true(b2.build() is Ok(_))
  let b3 = @cronexpr.CronBuilder::new()
    .every_n_seconds(15)
    .on_months([1, 6, 12])
  assert_eq(b3.to_cron_string(), "*/15 * * * 1,6,12 *")
  match b3.build() {
    Ok(expr) => assert_true(expr.has_seconds())
    Err(e) => fail("\{e}")
  }
}

///|
test "human readable descriptions in zh and en including Quartz rules" {
  let cases = [
    (
      "0 9 * * 1-5", "每周一至周五 09:00 执行", "At 09:00, Monday through Friday",
    ),
    ("*/5 * * * *", "每隔 5 分钟 执行", "Every 5 minutes"),
    (
      "0 0 L * *", "每月最后一天 00:00 执行", "At 00:00, on the last day of the month",
    ),
    (
      "0 9 15W * *", "每月最接近 15 日的工作日 09:00 执行", "At 09:00, on the nearest weekday to day 15 of the month",
    ),
    (
      "0 10 * * 5L", "每月最后一个周五 10:00 执行", "At 10:00, on the last Friday of the month",
    ),
    (
      "0 10 * * 1#2", "每月第 2 个周一 10:00 执行", "At 10:00, on the 2nd Monday of the month",
    ),
  ]
  for item in cases {
    let (raw, expected_zh, expected_en) = item
    match @cronexpr.parse(raw) {
      Ok(expr) => {
        assert_eq(expr.describe_zh(), expected_zh)
        assert_eq(expr.describe_en(), expected_en)
      }
      Err(e) => fail("failed to parse \{raw}: \{e}")
    }
  }
}
