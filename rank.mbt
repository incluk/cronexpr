///|
/// Frequency and health ranking entry for a job registered in a `Scheduler`.
#derive(Eq, Debug)
pub(all) struct RankedJob {
  name : String
  canonical : String
  enabled : Bool
  runs_in_window : Int32
  health_score : Int32
}

///|
/// Ranks all enabled jobs in this `Scheduler` over `[start, end]` from highest
/// execution frequency (hottest) to lowest, along with each job's lint health score.
pub fn Scheduler::rank_by_frequency(
  self : Scheduler,
  start : DateTime,
  end : DateTime,
  limit_per_job~ : Int32 = 10000,
) -> Array[RankedJob] {
  let ranked : Array[RankedJob] = []
  for j in self.jobs {
    if !j.enabled {
      continue
    }
    let count = j.expr.count_between(start, end, limit=limit_per_job)
    ranked.push({
      name: j.name,
      canonical: j.expr.to_canonical_string(),
      enabled: j.enabled,
      runs_in_window: count,
      health_score: j.expr.health_score(),
    })
  }
  ranked.sort_by(fn(a, b) {
    if a.runs_in_window != b.runs_in_window {
      b.runs_in_window.compare(a.runs_in_window)
    } else {
      a.name.compare(b.name)
    }
  })
  ranked
}
