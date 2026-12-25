///|
test "run_cli dispatches parse, next, lint, diff, natural, dialect, and json" {
  let (c0, out0) = @cronexpr.run_cli(["help"])
  assert_eq(c0, 0)
  assert_true(out0.contains("cronexpr CLI"))

  let (c1, out1) = @cronexpr.run_cli(["parse", "0 9 * * MON-FRI"])
  assert_eq(c1, 0)
  assert_true(out1.contains("canonical: 0 9 * * 1-5"))

  let (c2, out2) = @cronexpr.run_cli([
    "next", "0 9 * * *", "2026-12-24T08:00:00", "2",
  ])
  assert_eq(c2, 0)
  assert_eq(out2, "2026-12-24 09:00:00\n2026-12-25 09:00:00")

  let (c3, out3) = @cronexpr.run_cli(["lint", "0 9 15 * 1"])
  assert_eq(c3, 0)
  assert_true(out3.contains("W002"))

  let (c4, out4) = @cronexpr.run_cli(["diff", "@daily", "0 0 * * *"])
  assert_eq(c4, 0)
  assert_true(out4.contains("No semantic change"))

  let (c5, out5) = @cronexpr.run_cli(["natural", "每工作日 09:00"])
  assert_eq(c5, 0)
  assert_eq(out5, "0 9 * * 1-5")

  let (c6, out6) = @cronexpr.run_cli(["dialect", "aws", "30 9 * * MON-FRI"])
  assert_eq(c6, 0)
  assert_eq(out6, "cron(30 9 ? * 2-6 *)")

  let (c7, out7) = @cronexpr.run_cli(["dialect", "systemd", "0 9 * * 1-5"])
  assert_eq(c7, 0)
  assert_eq(out7, "Mon..Fri *-*-* 09:00:00")

  let (c8, out8) = @cronexpr.run_cli(["json", "0 9 * * 1-5"])
  assert_eq(c8, 0)
  assert_true(out8.contains("\"health_score\":100"))

  let (c8b, out8b) = @cronexpr.run_cli(["explain", "0 9 * * 1-5"])
  assert_eq(c8b, 0)
  assert_true(out8b.contains("day_of_week"))

  let (c8c, out8c) = @cronexpr.run_cli(["calendar", "0 9 * * 1-5", "2027", "1"])
  assert_eq(c8c, 0)
  assert_true(out8c.contains("2027-01 (21 runs)"))

  let (c8d, out8d) = @cronexpr.run_cli(["rrule", "0 9 * * 1-5"])
  assert_eq(c8d, 0)
  assert_true(out8d.contains("FREQ=WEEKLY"))

  let (c8e, out8e) = @cronexpr.run_cli(["auto", "cron(30 9 ? * 2-6 *)"])
  assert_eq(c8e, 0)
  assert_true(out8e.contains("canonical: 30 9 * * 1-5"))

  let (c9, _) = @cronexpr.run_cli(["unknown-cmd"])
  assert_eq(c9, 1)
}
