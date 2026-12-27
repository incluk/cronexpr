///|
/// Built-in zero-dependency IANA timezone identifiers with automatic Daylight Saving Time (DST)
/// transition rules covering North America, Europe, Asia, and Oceania.
#derive(Eq, Debug)
pub(all) enum IanaZone {
  Utc
  AsiaShanghai
  AsiaTokyo
  AsiaSingapore
  AsiaKolkata
  EuropeLondon
  EuropeBerlin
  EuropeParis
  AmericaNewYork
  AmericaChicago
  AmericaDenver
  AmericaLosAngeles
  AustraliaSydney
  PacificAuckland
}

///|
/// Returns the canonical IANA timezone name (e.g. `"America/New_York"`).
pub fn IanaZone::name(self : IanaZone) -> String {
  match self {
    Utc => "UTC"
    AsiaShanghai => "Asia/Shanghai"
    AsiaTokyo => "Asia/Tokyo"
    AsiaSingapore => "Asia/Singapore"
    AsiaKolkata => "Asia/Kolkata"
    EuropeLondon => "Europe/London"
    EuropeBerlin => "Europe/Berlin"
    EuropeParis => "Europe/Paris"
    AmericaNewYork => "America/New_York"
    AmericaChicago => "America/Chicago"
    AmericaDenver => "America/Denver"
    AmericaLosAngeles => "America/Los_Angeles"
    AustraliaSydney => "Australia/Sydney"
    PacificAuckland => "Pacific/Auckland"
  }
}

///|
pub impl Show for IanaZone with fn output(self, logger) {
  logger.write_string(self.name())
}

///|
/// Parses an IANA timezone name (case-insensitive, e.g. `"America/New_York"`,
/// `"Asia/Shanghai"`, `"Europe/London"`, `"Australia/Sydney"`, `"UTC"`).
pub fn IanaZone::parse(name : String) -> Result[IanaZone, CronError] {
  match to_ascii_upper(trim_ascii(name)) {
    "UTC" | "ETC/UTC" | "ETC/GMT" | "Z" => Ok(Utc)
    "ASIA/SHANGHAI" | "ASIA/CHONGQING" | "ASIA/HONG_KONG" | "ASIA/TAIPEI" =>
      Ok(AsiaShanghai)
    "ASIA/TOKYO" => Ok(AsiaTokyo)
    "ASIA/SINGAPORE" => Ok(AsiaSingapore)
    "ASIA/KOLKATA" | "ASIA/CALCUTTA" => Ok(AsiaKolkata)
    "EUROPE/LONDON" => Ok(EuropeLondon)
    "EUROPE/BERLIN" => Ok(EuropeBerlin)
    "EUROPE/PARIS" => Ok(EuropeParis)
    "AMERICA/NEW_YORK" => Ok(AmericaNewYork)
    "AMERICA/CHICAGO" => Ok(AmericaChicago)
    "AMERICA/DENVER" => Ok(AmericaDenver)
    "AMERICA/LOS_ANGELES" => Ok(AmericaLosAngeles)
    "AUSTRALIA/SYDNEY" | "AUSTRALIA/MELBOURNE" => Ok(AustraliaSydney)
    "PACIFIC/AUCKLAND" => Ok(PacificAuckland)
    _ => Err(InvalidTimeZone("unsupported IANA timezone '\{name}'"))
  }
}

///|
/// Policy controlling how `CronExpr::next_in_iana` handles wall-clock times that
/// fall inside a non-existent Spring-Forward DST gap (e.g. `02:30` on US DST start day).
#derive(Eq, Debug)
pub(all) enum DstGapPolicy {
  /// Skip the non-existent wall-clock occurrence and advance to the next valid trigger.
  SkipGap
  /// Shift the non-existent wall-clock trigger forward to the exact instant after the gap
  /// (e.g. `02:30 EST` gap -> `03:00 EDT`, matching systemd/enterprise timer behavior).
  ShiftForward
}

///|
/// Exact classification of a local wall-clock `DateTime` inside an `IanaZone`.
#derive(Eq, Debug)
pub(all) enum WallTimeResolution {
  /// Unambiguous local wall-clock mapping to `(utc_epoch_seconds, utc_offset_minutes, is_dst)`.
  Unambiguous(Int64, Int32, Bool)
  /// Non-existent wall-clock inside a Spring-Forward gap; holds `(post_gap_utc_seconds, dst_offset_minutes)`.
  SpringForwardGap(Int64, Int32)
  /// Ambiguous wall-clock occurring twice during Fall-Back; holds
  /// `(first_dst_utc_seconds, dst_offset_minutes, second_std_utc_seconds, std_offset_minutes)`.
  FallBackFold(Int64, Int32, Int64, Int32)
}

///|
fn nth_weekday_day_in_month(
  year : Int32,
  month : Int32,
  dow : Int32,
  nth : Int32,
) -> Int32 {
  let first : DateTime = { year, month, day: 1, hour: 0, minute: 0, second: 0, }
  let first_dow = first.day_of_week()
  let delta = (dow - first_dow + 7) % 7
  1 + delta + (nth - 1) * 7
}

///|
fn last_weekday_day_in_month(year : Int32, month : Int32, dow : Int32) -> Int32 {
  let dim = days_in_month(year, month)
  let last : DateTime = {
    year,
    month,
    day: dim,
    hour: 0,
    minute: 0,
    second: 0,
  }
  let last_dow = last.day_of_week()
  let delta = (last_dow - dow + 7) % 7
  dim - delta
}

///|
/// Returns `(std_offset_mins, dst_offset_mins, dst_transitions_utc_for_year)`
/// where `dst_transitions_utc_for_year` is `Some((dst_start_utc, dst_end_utc))` for DST zones.
fn iana_zone_year_params(
  zone : IanaZone,
  year : Int32,
) -> (Int32, Int32, (Int64, Int64)?) {
  match zone {
    Utc => (0, 0, None)
    AsiaShanghai | AsiaSingapore => (480, 480, None)
    AsiaTokyo => (540, 540, None)
    AsiaKolkata => (330, 330, None)
    // US rules (since 2007): 2nd Sun in Mar at 02:00 std -> 1st Sun in Nov at 02:00 dst
    AmericaNewYork | AmericaChicago | AmericaDenver | AmericaLosAngeles => {
      let std_off = match zone {
        AmericaNewYork => -300
        AmericaChicago => -360
        AmericaDenver => -420
        _ => -480
      }
      let dst_off = std_off + 60
      let mar_d = nth_weekday_day_in_month(year, 3, 0, 2)
      let nov_d = nth_weekday_day_in_month(year, 11, 0, 1)
      let start_local : DateTime = {
        year,
        month: 3,
        day: mar_d,
        hour: 2,
        minute: 0,
        second: 0,
      }
      let end_local : DateTime = {
        year,
        month: 11,
        day: nov_d,
        hour: 2,
        minute: 0,
        second: 0,
      }
      let start_utc = start_local.to_unix_seconds() - std_off.to_int64() * 60L
      let end_utc = end_local.to_unix_seconds() - dst_off.to_int64() * 60L
      (std_off, dst_off, Some((start_utc, end_utc)))
    }
    // EU/UK rules: Last Sun in Mar at 01:00 UTC -> Last Sun in Oct at 01:00 UTC
    EuropeLondon | EuropeBerlin | EuropeParis => {
      let std_off = if zone == EuropeLondon { 0 } else { 60 }
      let dst_off = std_off + 60
      let mar_d = last_weekday_day_in_month(year, 3, 0)
      let oct_d = last_weekday_day_in_month(year, 10, 0)
      let start_dt : DateTime = {
        year,
        month: 3,
        day: mar_d,
        hour: 1,
        minute: 0,
        second: 0,
      }
      let end_dt : DateTime = {
        year,
        month: 10,
        day: oct_d,
        hour: 1,
        minute: 0,
        second: 0,
      }
      (
        std_off,
        dst_off,
        Some((start_dt.to_unix_seconds(), end_dt.to_unix_seconds())),
      )
    }
    // Australia/Sydney: DST ends 1st Sun Apr 03:00 AEDT (+11), starts 1st Sun Oct 02:00 AEST (+10)
    AustraliaSydney => {
      let std_off = 600
      let dst_off = 660
      let apr_d = nth_weekday_day_in_month(year, 4, 0, 1)
      let oct_d = nth_weekday_day_in_month(year, 10, 0, 1)
      let end_local : DateTime = {
        year,
        month: 4,
        day: apr_d,
        hour: 3,
        minute: 0,
        second: 0,
      }
      let start_local : DateTime = {
        year,
        month: 10,
        day: oct_d,
        hour: 2,
        minute: 0,
        second: 0,
      }
      let end_utc = end_local.to_unix_seconds() - dst_off.to_int64() * 60L
      let start_utc = start_local.to_unix_seconds() - std_off.to_int64() * 60L
      (std_off, dst_off, Some((start_utc, end_utc)))
    }
    // Pacific/Auckland: DST ends 1st Sun Apr 03:00 NZDT (+13), starts Last Sun Sep 02:00 NZST (+12)
    PacificAuckland => {
      let std_off = 720
      let dst_off = 780
      let apr_d = nth_weekday_day_in_month(year, 4, 0, 1)
      let sep_d = last_weekday_day_in_month(year, 9, 0)
      let end_local : DateTime = {
        year,
        month: 4,
        day: apr_d,
        hour: 3,
        minute: 0,
        second: 0,
      }
      let start_local : DateTime = {
        year,
        month: 9,
        day: sep_d,
        hour: 2,
        minute: 0,
        second: 0,
      }
      let end_utc = end_local.to_unix_seconds() - dst_off.to_int64() * 60L
      let start_utc = start_local.to_unix_seconds() - std_off.to_int64() * 60L
      (std_off, dst_off, Some((start_utc, end_utc)))
    }
  }
}

///|
/// Returns `(offset_minutes, is_dst)` for `zone` at an exact UTC Unix epoch timestamp.
pub fn IanaZone::offset_at_utc(
  self : IanaZone,
  utc_seconds : Int64,
) -> (Int32, Bool) {
  let days = if utc_seconds >= 0L { utc_seconds / 86400L } else { 0L }
  let (utc_year, _, _) = civil_from_days(days)
  let (std_off, dst_off, trans) = iana_zone_year_params(self, utc_year)
  match trans {
    None => (std_off, false)
    Some((start_utc, end_utc)) => {
      let in_dst = if start_utc < end_utc {
        utc_seconds >= start_utc && utc_seconds < end_utc
      } else {
        utc_seconds < end_utc || utc_seconds >= start_utc
      }
      if in_dst {
        (dst_off, true)
      } else {
        (std_off, false)
      }
    }
  }
}

///|
/// Converts an exact UTC `DateTime` into the corresponding local `ZonedDateTime` in `self`.
pub fn IanaZone::utc_to_local(
  self : IanaZone,
  utc_dt : DateTime,
) -> Result[ZonedDateTime, CronError] {
  let utc_ts = utc_dt.to_unix_seconds()
  let (off_mins, _) = self.offset_at_utc(utc_ts)
  let local_ts = utc_ts + off_mins.to_int64() * 60L
  match DateTime::from_unix_seconds(local_ts) {
    Ok(local_dt) =>
      Ok({ local_time: local_dt, tz: { offset_minutes: off_mins, }, })
    Err(e) => Err(e)
  }
}

///|
/// Resolves a local wall-clock `DateTime` in `self` into its exact `WallTimeResolution`
/// (detecting unambiguous instants, non-existent Spring-Forward gaps, and ambiguous Fall-Back folds).
pub fn IanaZone::resolve_local(
  self : IanaZone,
  local_dt : DateTime,
) -> WallTimeResolution {
  let (std_off, dst_off, trans) = iana_zone_year_params(self, local_dt.year)
  let wall_secs = local_dt.to_unix_seconds()
  let cand_std_utc = wall_secs - std_off.to_int64() * 60L
  match trans {
    None => Unambiguous(cand_std_utc, std_off, false)
    Some(_) => {
      let cand_dst_utc = wall_secs - dst_off.to_int64() * 60L
      let (_, dst_at_dst) = self.offset_at_utc(cand_dst_utc)
      let (_, dst_at_std) = self.offset_at_utc(cand_std_utc)
      match (dst_at_dst, dst_at_std) {
        (false, false) => Unambiguous(cand_std_utc, std_off, false)
        (true, true) => Unambiguous(cand_dst_utc, dst_off, true)
        (false, true) => {
          // Spring-forward gap: compute exact transition end instant
          let (_, _, tr_opt) = iana_zone_year_params(self, local_dt.year)
          let post_gap_utc = match tr_opt {
            Some((start_u, _)) => start_u
            None => cand_std_utc
          }
          SpringForwardGap(post_gap_utc, dst_off)
        }
        (true, false) =>
          FallBackFold(cand_dst_utc, dst_off, cand_std_utc, std_off)
      }
    }
  }
}

///|
/// Computes the next trigger strictly after `after_utc` (a UTC `DateTime`) when this
/// `CronExpr` is evaluated in `zone` (handling DST Spring-Forward gaps and Fall-Back folds).
/// Returns `Some((trigger_utc, trigger_local_zoned))`.
pub fn CronExpr::next_in_iana(
  self : CronExpr,
  after_utc : DateTime,
  zone : IanaZone,
  gap_policy~ : DstGapPolicy = SkipGap,
) -> (DateTime, ZonedDateTime)? {
  let after_ts = after_utc.to_unix_seconds()
  // Start wall-clock search 2 hours before local wall time so Fall-Back folds are never missed
  let seed_utc_ts = if after_ts >= 7200L { after_ts - 7200L } else { 0L }
  let seed_utc = match DateTime::from_unix_seconds(seed_utc_ts) {
    Ok(d) => d
    Err(_) => after_utc
  }
  let mut cursor_wall = match zone.utc_to_local(seed_utc) {
    Ok(z) => z.local_time()
    Err(_) => after_utc
  }
  for iter = 0; iter < 5000; iter = iter + 1 {
    let cand_wall = match self.next(cursor_wall) {
      Some(d) => d
      None => return None
    }
    cursor_wall = cand_wall
    match zone.resolve_local(cand_wall) {
      Unambiguous(u_ts, off, _) =>
        if u_ts > after_ts {
          match
            (
              DateTime::from_unix_seconds(u_ts),
              DateTime::from_unix_seconds(u_ts + off.to_int64() * 60L),
            ) {
            (Ok(u_dt), Ok(loc_dt)) =>
              return Some(
                (u_dt, { local_time: loc_dt, tz: { offset_minutes: off, }, }),
              )
            _ => ()
          }
        }
      SpringForwardGap(post_gap_utc, dst_off) =>
        match gap_policy {
          SkipGap => continue
          ShiftForward =>
            if post_gap_utc > after_ts {
              match
                (
                  DateTime::from_unix_seconds(post_gap_utc),
                  DateTime::from_unix_seconds(
                    post_gap_utc + dst_off.to_int64() * 60L,
                  ),
                ) {
                (Ok(u_dt), Ok(loc_dt)) =>
                  return Some(
                    (
                      u_dt,
                      { local_time: loc_dt, tz: { offset_minutes: dst_off, }, },
                    ),
                  )
                _ => ()
              }
            }
        }
      FallBackFold(first_utc, dst_off, _, _) =>
        // Standard Vixie / Kubernetes CronJob rule: fire once on the first occurrence
        if first_utc > after_ts {
          match
            (
              DateTime::from_unix_seconds(first_utc),
              DateTime::from_unix_seconds(first_utc + dst_off.to_int64() * 60L),
            ) {
            (Ok(u_dt), Ok(loc_dt)) =>
              return Some(
                (
                  u_dt,
                  { local_time: loc_dt, tz: { offset_minutes: dst_off, }, },
                ),
              )
            _ => ()
          }
        }
    }
  }
  None
}

///|
/// Computes up to `count` upcoming DST-aware triggers strictly after `after_utc` in `zone`.
pub fn CronExpr::next_n_in_iana(
  self : CronExpr,
  after_utc : DateTime,
  zone : IanaZone,
  count : Int32,
  gap_policy~ : DstGapPolicy = SkipGap,
) -> Array[(DateTime, ZonedDateTime)] {
  let out : Array[(DateTime, ZonedDateTime)] = []
  if count <= 0 {
    return out
  }
  let mut cur = after_utc
  for i = 0; i < count; i = i + 1 {
    match self.next_in_iana(cur, zone, gap_policy~) {
      Some((u_dt, z_dt)) => {
        out.push((u_dt, z_dt))
        cur = u_dt
      }
      None => break
    }
  }
  out
}
