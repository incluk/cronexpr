///|
/// A quiet/idle maintenance slot between scheduled job runs where no enabled job triggers.
#derive(Eq, Debug)
pub(all) struct IdleWindow {
  start : DateTime
  end : DateTime
  duration_seconds : Int64
}

///|
pub impl Show for IdleWindow with fn output(self, logger) {
  logger.write_string(
    "\{self.start} .. \{self.end} (\{format_duration_en(self.duration_seconds)})",
  )
}

///|
/// Finds all idle gaps of at least `min_gap_seconds` (default 1800s = 30m)
/// within `[start, end]` where NO enabled job in this `Scheduler` triggers.
/// Ideal for finding safe zero-impact windows for database migrations or deploys.
pub fn Scheduler::find_idle_windows(
  self : Scheduler,
  start : DateTime,
  end : DateTime,
  min_gap_seconds~ : Int64 = 1800L,
  limit~ : Int32 = 5000,
) -> Array[IdleWindow] {
  let gaps : Array[IdleWindow] = []
  if start >= end {
    return gaps
  }
  let events = self.timeline(start, end, limit~)
  let mut prev_dt = start
  for ev in events {
    let dur = ev.at.diff_seconds(prev_dt)
    if dur >= min_gap_seconds {
      gaps.push({ start: prev_dt, end: ev.at, duration_seconds: dur, })
    }
    if ev.at > prev_dt {
      prev_dt = ev.at
    }
  }
  let tail = end.diff_seconds(prev_dt)
  if tail >= min_gap_seconds {
    gaps.push({ start: prev_dt, end, duration_seconds: tail, })
  }
  gaps
}

///|
/// Returns the single longest idle window within `[start, end]` across all enabled jobs.
pub fn Scheduler::longest_idle_window(
  self : Scheduler,
  start : DateTime,
  end : DateTime,
  limit~ : Int32 = 5000,
) -> IdleWindow? {
  let gaps = self.find_idle_windows(start, end, min_gap_seconds=1L, limit~)
  if gaps.length() == 0 {
    return None
  }
  let mut best = gaps[0]
  for i = 1; i < gaps.length(); i = i + 1 {
    if gaps[i].duration_seconds > best.duration_seconds {
      best = gaps[i]
    }
  }
  Some(best)
}
