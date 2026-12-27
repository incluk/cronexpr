///|
test "run_cli declarative argparse dispatches all subcommands, options, and strict/export flags" {
  let (c0, out0) = @cronexpr.run_cli(["help"])
  assert_eq(c0, 0)
  assert_true(out0.contains("cronexpr"))

  let (cv, outv) = @cronexpr.run_cli(["--version"])
  assert_eq(cv, 0)
  assert_true(outv.contains("0.2.0"))

  let (c1, out1) = @cronexpr.run_cli(["parse", "0 9 * * MON-FRI"])
  assert_eq(c1, 0)
  assert_true(out1.contains("canonical: 0 9 * * 1-5"))

  // Caret diagnostic on parse error
  let (c1_err, out1_err) = @cronexpr.run_cli(["parse", "0 25 * * *"])
  assert_eq(c1_err, 1)
  assert_true(out1_err.contains("--> expression:1:3"))

  let (c2, out2) = @cronexpr.run_cli([
    "next", "0 9 * * *", "2026-12-24T08:00:00", "2",
  ])
  assert_eq(c2, 0)
  assert_eq(out2, "2026-12-24 09:00:00\n2026-12-25 09:00:00")

  // Zoned --tz (fixed & IANA DST) and --holiday options on next
  let (c2_tz, out2_tz) = @cronexpr.run_cli([
    "next", "--tz", "+08:00", "0 9 * * *", "2026-12-24T08:00:00", "1",
  ])
  assert_eq(c2_tz, 0)
  assert_eq(out2_tz, "2026-12-24T09:00:00+08:00")

  let (c2_iana, out2_iana) = @cronexpr.run_cli([
    "next", "--tz", "America/New_York", "30 2 * * *", "2027-03-13T12:00:00", "1",
  ])
  assert_eq(c2_iana, 0)
  assert_eq(out2_iana, "2027-03-15T02:30:00-04:00")

  let (c_ast, out_ast) = @cronexpr.run_cli(["ast", "0-59/1 9-12,11-15 * * *"])
  assert_eq(c_ast, 0)
  assert_true(out_ast.contains("folded    : * 9-15 * * *"))

  let (c2_hol, out2_hol) = @cronexpr.run_cli([
    "next", "--holiday", "cn", "0 9 1 * *", "2026-12-25T00:00:00", "1",
  ])
  assert_eq(c2_hol, 0)
  assert_eq(out2_hol, "2027-01-04 09:00:00")

  // Strict lint mode exits 1 on W002 warning
  let (c3, out3) = @cronexpr.run_cli(["lint", "0 9 15 * 1"])
  assert_eq(c3, 0)
  assert_true(out3.contains("W002"))
  let (c3_strict, _) = @cronexpr.run_cli(["lint", "--strict", "0 9 15 * 1"])
  assert_eq(c3_strict, 1)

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

  // Export .ics and Kubernetes YAML
  let (ce_ics, out_ics) = @cronexpr.run_cli([
    "export", "--format", "ics", "--name", "Standup", "-n", "2", "0 9 * * 1-5",
  ])
  assert_eq(ce_ics, 0)
  assert_true(out_ics.contains("BEGIN:VCALENDAR"))

  let (ce_k8s, out_k8s) = @cronexpr.run_cli([
    "export", "-f", "k8s", "--name", "db-backup", "0 2 * * *",
  ])
  assert_eq(ce_k8s, 0)
  assert_true(out_k8s.contains("kind: CronJob"))

  let (ch, out_hm) = @cronexpr.run_cli(["heatmap", "0 9 * * 1-5", "2026-12-21"])
  assert_eq(ch, 0)
  assert_true(out_hm.contains("Weekly Heatmap"))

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
