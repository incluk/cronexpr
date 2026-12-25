///|
/// Daylight Saving Time (DST) transition risk classification for local-time schedules.
#derive(Eq, Debug)
pub(all) enum DstRisk {
  Safe
  TransitionHourRisk
}

///|
pub impl Show for DstRisk with fn output(self, logger) {
  match self {
    Safe => logger.write_string("SAFE")
    TransitionHourRisk => logger.write_string("TRANSITION_HOUR_RISK")
  }
}

///|
/// DST transition safety audit report produced by `CronExpr::check_dst_safety`.
#derive(Eq, Debug)
pub(all) struct DstAuditReport {
  risk : DstRisk
  affected_hours : Array[Int32]
  recommendation : String
}

///|
/// Checks whether this `CronExpr` schedules triggers during standard DST transition hours
/// (`01:00`, `02:00`, `03:00` local time), where Spring-Forward skips runs and Fall-Back
/// can trigger duplicate runs in DST-observing zones (US/EU).
pub fn CronExpr::check_dst_safety(self : CronExpr) -> DstAuditReport {
  let affected : Array[Int32] = []
  for h in [1, 2, 3] {
    if self.hour.contains(h) {
      affected.push(h)
    }
  }
  if affected.length() == 0 {
    {
      risk: Safe,
      affected_hours: [],
      recommendation: "no triggers fall in 01:00-03:59 DST transition window",
    }
  } else {
    {
      risk: TransitionHourRisk,
      affected_hours: affected,
      recommendation: "schedule runs during 01:00-03:59; run in UTC or move to 04:00+ to avoid DST skip/duplicate runs",
    }
  }
}
