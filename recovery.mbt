///|
/// Policy controlling how a scheduler recovers triggers missed during downtime
/// (inspired by Quartz / Airflow / Celery misfire semantics).
#derive(Eq, Debug)
pub(all) enum MisfirePolicy {
  /// Ignore all missed runs and simply wait for the next future trigger after `now`.
  IgnoreMissed
  /// Coalesce all missed runs into a single immediate catch-up execution at `now`.
  FireOnceNow
  /// Replay every missed trigger sequentially (up to `max_catchup`).
  FireAllMissed
}

///|
/// Detailed report returned by `CronExpr::recover_misfires`.
#derive(Eq, Debug)
pub(all) struct MisfireReport {
  last_run : DateTime
  now : DateTime
  missed_triggers : Array[DateTime]
  action_triggers : Array[DateTime]
  skipped_count : Int32
  next_regular_run : DateTime?
}

///|
/// Evaluates missed triggers strictly in `(last_run, now]` after a process outage
/// and computes the exact catch-up actions according to `policy`.
pub fn CronExpr::recover_misfires(
  self : CronExpr,
  last_run : DateTime,
  now : DateTime,
  policy : MisfirePolicy,
  max_catchup~ : Int32 = 100,
) -> MisfireReport {
  let missed : Array[DateTime] = []
  if last_run < now {
    let mut cursor = last_run
    while missed.length() < max_catchup {
      match self.next(cursor) {
        Some(dt) => {
          if dt > now {
            break
          }
          missed.push(dt)
          cursor = dt
        }
        None => break
      }
    }
  }
  let (actions, skipped) = if missed.length() == 0 {
    ([], 0)
  } else {
    match policy {
      IgnoreMissed => ([], missed.length())
      FireOnceNow => ([now], missed.length() - 1)
      FireAllMissed => (missed.copy(), 0)
    }
  }
  {
    last_run,
    now,
    missed_triggers: missed,
    action_triggers: actions,
    skipped_count: skipped,
    next_regular_run: self.next(now),
  }
}
