///|
/// Operational risk classification for a Cron schedule in multi-tenant platforms.
#derive(Eq, Debug)
pub(all) enum RiskTier {
  Low
  Medium
  High
  Critical
}

///|
pub impl Show for RiskTier with fn output(self, logger) {
  match self {
    Low => logger.write_string("LOW")
    Medium => logger.write_string("MEDIUM")
    High => logger.write_string("HIGH")
    Critical => logger.write_string("CRITICAL")
  }
}

///|
/// Risk and complexity assessment report for a `CronExpr`.
#derive(Eq, Debug)
pub(all) struct RiskAssessment {
  tier : RiskTier
  estimated_yearly_runs : Int32
  health_score : Int32
  reasons : Array[String]
}

///|
/// Assesses operational risk of this `CronExpr` for the given `year` (default 2027),
/// classifying it into `Low`, `Medium`, `High`, or `Critical` based on frequency,
/// sub-minute triggers, and static lint diagnostics.
pub fn CronExpr::assess_risk(
  self : CronExpr,
  year~ : Int32 = 2027,
) -> RiskAssessment {
  let reasons : Array[String] = []
  let score = self.health_score()
  let yearly = self.estimate_yearly_runs(year, limit=100000)
  let mut tier = Low
  if score <= 40 {
    tier = Critical
    reasons.push("critical lint error (health_score=\{score}/100)")
  }
  if self.has_seconds && self.second.values.length() > 1 {
    tier = Critical
    reasons.push(
      "sub-minute execution (\{self.second.values.length()} triggers/active minute)",
    )
  } else if yearly >= 50000 {
    if tier != Critical {
      tier = High
    }
    reasons.push("very high annual run volume (\{yearly}+ runs/year)")
  } else if yearly >= 5000 {
    if tier == Low {
      tier = Medium
    }
    reasons.push("moderate annual run volume (\{yearly} runs/year)")
  }
  if self.has_warnings() && tier == Low {
    tier = Medium
    reasons.push("contains static lint warnings")
  }
  if reasons.length() == 0 {
    reasons.push("clean, low-frequency schedule (\{yearly} runs/year)")
  }
  { tier, estimated_yearly_runs: yearly, health_score: score, reasons, }
}
