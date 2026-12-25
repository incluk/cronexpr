///|
/// A group of jobs in a `Scheduler` that share semantically identical Cron schedules.
#derive(Eq, Debug)
pub(all) struct DuplicateScheduleGroup {
  canonical : String
  job_names : Array[String]
}

///|
/// Finds groups of 2 or more jobs in this `Scheduler` whose Cron expressions
/// are semantically identical (even if written differently, e.g. `@daily` vs `0 0 * * *`).
pub fn Scheduler::find_duplicate_schedules(
  self : Scheduler,
) -> Array[DuplicateScheduleGroup] {
  let groups : Array[DuplicateScheduleGroup] = []
  let visited = Array::make(self.jobs.length(), false)
  for i = 0; i < self.jobs.length(); i = i + 1 {
    if visited[i] {
      continue
    }
    let names : Array[String] = [self.jobs[i].name]
    visited[i] = true
    for j = i + 1; j < self.jobs.length(); j = j + 1 {
      if !visited[j] && self.jobs[i].expr.equivalent(self.jobs[j].expr) {
        names.push(self.jobs[j].name)
        visited[j] = true
      }
    }
    if names.length() >= 2 {
      groups.push({
        canonical: self.jobs[i].expr.to_canonical_string(),
        job_names: names,
      })
    }
  }
  groups
}

///|
/// Computes the Jaccard trigger similarity between `self` and `other` over `[start, end]`
/// in basis points (`0..10000`, where `10000` = 100% identical trigger sets, `0` = disjoint).
pub fn CronExpr::jaccard_similarity_bps(
  self : CronExpr,
  other : CronExpr,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 2000,
) -> Int32 {
  let a = self.between(start, end, limit~)
  let b = other.between(start, end, limit~)
  if a.length() == 0 && b.length() == 0 {
    return 10000
  }
  let mut i = 0
  let mut j = 0
  let mut inter = 0
  let mut union_cnt = 0
  while i < a.length() && j < b.length() {
    let cmp = Compare::compare(a[i], b[j])
    if cmp == 0 {
      inter += 1
      union_cnt += 1
      i += 1
      j += 1
    } else if cmp < 0 {
      union_cnt += 1
      i += 1
    } else {
      union_cnt += 1
      j += 1
    }
  }
  union_cnt += a.length() - i + (b.length() - j)
  if union_cnt == 0 {
    10000
  } else {
    inter * 10000 / union_cnt
  }
}
