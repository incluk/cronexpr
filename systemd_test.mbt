///|
test "to_systemd_on_calendar converts standard Cron expressions" {
  let e1 = match @cronexpr.parse("0 9 * * 1-5") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(e1.to_systemd_on_calendar(), Ok("Mon..Fri *-*-* 09:00:00"))
  let e2 = match @cronexpr.parse("*/15 * * * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_eq(e2.to_systemd_on_calendar(), Ok("*-*-* *:00/15:00"))
  let e3 = match @cronexpr.parse("0 23 L * *") {
    Ok(e) => e
    Err(e) => fail("\{e}")
  }
  assert_true(e3.to_systemd_on_calendar() is Err(_))
}

///|
test "to_k8s_cronjob_yaml generates valid Kubernetes manifest" {
  let e = match @cronexpr.parse("0 2 * * *") {
    Ok(v) => v
    Err(err) => fail("\{err}")
  }
  match e.to_k8s_cronjob_yaml("db-backup", "postgres:16", ["pg_dump", "prod"]) {
    Ok(yaml) => {
      assert_true(yaml.contains("kind: CronJob"))
      assert_true(yaml.contains("schedule: \"0 2 * * *\""))
      assert_true(yaml.contains("image: postgres:16"))
      assert_true(yaml.contains("command: [\"pg_dump\", \"prod\"]"))
    }
    Err(err) => fail("\{err}")
  }
}
