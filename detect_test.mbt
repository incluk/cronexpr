///|
test "parse_aws_eventbridge and parse_auto detect all 7 formats" {
  // AWS EventBridge roundtrip: 2-6 (MON-FRI) -> 1-5
  match @cronexpr.parse_auto("cron(30 9 ? * 2-6 *)") {
    Ok((fmt, expr)) => {
      assert_eq(fmt, @cronexpr.AwsEventBridge)
      assert_eq(expr.to_canonical_string(), "30 9 * * 1-5")
    }
    Err(e) => fail("\{e}")
  }
  match @cronexpr.parse_auto("@daily") {
    Ok((fmt, _)) => assert_eq(fmt, @cronexpr.Macro)
    Err(e) => fail("\{e}")
  }
  match @cronexpr.parse_auto("H/15 * * * *", seed_key="worker-1") {
    Ok((fmt, _)) => assert_eq(fmt, @cronexpr.JenkinsHashed)
    Err(e) => fail("\{e}")
  }
  match @cronexpr.parse_auto("0 0 12 1 1 ? 2028-2030") {
    Ok((fmt, _)) => assert_eq(fmt, @cronexpr.Quartz7)
    Err(e) => fail("\{e}")
  }
  match @cronexpr.parse_auto("每工作日 09:00") {
    Ok((fmt, expr)) => {
      assert_eq(fmt, @cronexpr.NaturalLanguage)
      assert_eq(expr.to_canonical_string(), "0 9 * * 1-5")
    }
    Err(e) => fail("\{e}")
  }
  match
    @cronexpr.parse_auto("FREQ=WEEKLY;BYDAY=MO,WE,FR;BYHOUR=9;BYMINUTE=30") {
    Ok((fmt, expr)) => {
      assert_eq(fmt, @cronexpr.RRule)
      assert_eq(expr.to_canonical_string(), "30 9 * * 1,3,5")
    }
    Err(e) => fail("\{e}")
  }
  match @cronexpr.parse_auto("Mon..Fri *-*-* 09:00:00") {
    Ok((fmt, expr)) => {
      assert_eq(fmt, @cronexpr.SystemdCalendar)
      assert_eq(expr.to_canonical_string(), "0 9 * * 1-5")
    }
    Err(e) => fail("\{e}")
  }
}
