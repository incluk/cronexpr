///|
test "coverage: CronBuilder all fluent methods and presets" {
  let b1 = @cronexpr.CronBuilder::new()
    .at_second(30)
    .at_minute(15)
    .at_hour(10)
    .on_days_of_month([1, 15])
    .on_months([1, 6, 12])
  assert_eq(b1.to_cron_string(), "30 15 10 1,15 1,6,12 *")
  assert_true(b1.build() is Ok(_))

  let b2 = @cronexpr.CronBuilder::new()
    .every_n_minutes(20)
    .every_n_hours(2)
    .weekends()
  assert_eq(b2.to_cron_string(), "*/20 */2 * * 0,6")
  assert_true(b2.build() is Ok(_))

  let b3 = @cronexpr.CronBuilder::new().at_time(9, 0).on_nearest_weekday(15)
  assert_eq(b3.to_cron_string(), "0 9 15W * *")
  assert_true(b3.build() is Ok(_))

  let b4 = @cronexpr.CronBuilder::new().at_time(17, 0).on_last_weekday(5)
  assert_eq(b4.to_cron_string(), "0 17 * * 5L")
  assert_true(b4.build() is Ok(_))

  let b5 = @cronexpr.CronBuilder::new().at_time(10, 0).on_nth_weekday(1, 2)
  assert_eq(b5.to_cron_string(), "0 10 * * 1#2")
  assert_true(b5.build() is Ok(_))

  let b6 = @cronexpr.CronBuilder::new()
    .at_time(8, 30)
    .on_days_of_week([1, 3, 5])
  assert_eq(b6.to_cron_string(), "30 8 * * 1,3,5")
  assert_true(b6.build() is Ok(_))

  assert_true(@cronexpr.every_n_hours(4) is Ok(_))
  assert_true(@cronexpr.weekly_on(1, 9, 0) is Ok(_))
  assert_true(@cronexpr.monthly_on(15, 10, 30) is Ok(_))
  assert_true(@cronexpr.quarterly_start_at(0, 0) is Ok(_))
  assert_true(@cronexpr.stagger_daily(["j1", "j2", "j3"]).length() == 3)
}

///|
test "coverage: CLI error and prev/dialect branches" {
  let err_cases : Array[Array[String]] = [
    ["auto"],
    ["auto", "not a schedule"],
    ["parse"],
    ["parse", "bad"],
    ["next"],
    ["next", "bad", "2026-12-24T00:00:00"],
    ["next", "* * * * *", "bad-iso"],
    ["next", "* * * * *", "2026-12-24T00:00:00", "notnum"],
    ["lint"],
    ["lint", "bad"],
    ["diff"],
    ["diff", "bad", "* * * * *"],
    ["diff", "* * * * *", "bad"],
    ["natural"],
    ["natural", "gibberish"],
    ["dialect"],
    ["dialect", "aws", "bad"],
    ["dialect", "unknown", "* * * * *"],
    ["explain"],
    ["explain", "bad"],
    ["calendar"],
    ["calendar", "bad", "2027", "1"],
    ["calendar", "* * * * *", "bad", "1"],
    ["rrule"],
    ["rrule", "0 9 15 * 1"],
    ["json"],
    ["json", "bad"],
  ]
  for args in err_cases {
    let (code, _) = @cronexpr.run_cli(args)
    assert_eq(code, 1)
  }

  let (cp, out_p) = @cronexpr.run_cli([
    "prev", "0 9 * * *", "2026-12-24T10:00:00",
  ])
  assert_eq(cp, 0)
  assert_true(out_p.contains("2026-12-24 09:00:00"))

  for target in ["posix", "github", "spring", "quartz6", "quartz7"] {
    let (cd, _) = @cronexpr.run_cli(["dialect", target, "0 9 * * 1-5"])
    assert_eq(cd, 0)
  }
}

///|
test "coverage: DateTime, TimeZone, and CronRuntime edge branches" {
  assert_true(@cronexpr.DateTime::new(1969, 1, 1, 0, 0) is Err(_))
  assert_true(@cronexpr.DateTime::new(2026, 13, 1, 0, 0) is Err(_))
  assert_true(@cronexpr.DateTime::new(2026, 1, 1, 25, 0) is Err(_))
  assert_true(@cronexpr.DateTime::new(2026, 1, 1, 0, 61) is Err(_))
  assert_true(@cronexpr.DateTime::new(2026, 1, 1, 0, 0, second=61) is Err(_))
  assert_true(@cronexpr.DateTime::from_unix_seconds(-1L) is Err(_))

  match @cronexpr.TimeZone::from_offset(-5, minutes=30) {
    Ok(tz) => assert_eq(tz.format(), "-05:30")
    Err(e) => fail("\{e}")
  }
  assert_true(@cronexpr.TimeZone::from_offset(0, minutes=70) is Err(_))
  assert_true(@cronexpr.TimeZone::from_offset(16) is Err(_))
  assert_true(@cronexpr.TimeZone::parse("+0800") is Ok(_))

  // CronRuntime FireAllMissed, IgnoreMissed, set_enabled, and snapshot errors
  let t0 = match @cronexpr.DateTime::new(2026, 12, 24, 0, 0) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let t3 = match @cronexpr.DateTime::new(2026, 12, 24, 3, 10) {
    Ok(d) => d
    Err(e) => fail("\{e}")
  }
  let rt = @cronexpr.CronRuntime::new(t0)
  let _ = rt.register_job(
    "all-job",
    "0 * * * *",
    misfire_policy=@cronexpr.FireAllMissed,
  )
  let _ = rt.register_job(
    "ign-job",
    "0 * * * *",
    misfire_policy=@cronexpr.IgnoreMissed,
  )
  assert_true(rt.register_job("all-job", "0 * * * *") is Err(_))
  let events = rt.tick(t3)
  // all-job fires 01:00, 02:00, 03:00 (3 events); ign-job fires 0
  assert_eq(events.length(), 3)
  assert_true(rt.set_enabled("all-job", false))
  assert_true(rt.set_enabled("all-job", true))
  assert_false(rt.set_enabled("missing", false))
  assert_true(@cronexpr.CronRuntime::import_snapshot("BAD_HEADER") is Err(_))
}
