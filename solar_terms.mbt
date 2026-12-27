///|
/// The 24 traditional Chinese Solar Terms (`二十四节气`) ordered from `Xiaohan` (Jan) to `Dongzhi` (Dec).
#derive(Eq, Debug)
pub(all) enum SolarTerm {
  Xiaohan
  Dahan
  Lichun
  Yushui
  Jingzhe
  Chunfen
  Qingming
  Guyu
  Lixia
  Xiaoman
  Mangzhong
  Xiazhi
  Xiaoshu
  Dashu
  Liqiu
  Chushu
  Bailu
  Qiufen
  Hanlu
  Shuangjiang
  Lidong
  Xiaoxue
  Daxue
  Dongzhi
}

///|
/// Returns the Chinese name of this Solar Term (e.g. `"清明"`, `"冬至"`).
pub fn SolarTerm::name_zh(self : SolarTerm) -> String {
  match self {
    Xiaohan => "小寒"
    Dahan => "大寒"
    Lichun => "立春"
    Yushui => "雨水"
    Jingzhe => "惊蛰"
    Chunfen => "春分"
    Qingming => "清明"
    Guyu => "谷雨"
    Lixia => "立夏"
    Xiaoman => "小满"
    Mangzhong => "芒种"
    Xiazhi => "夏至"
    Xiaoshu => "小暑"
    Dashu => "大暑"
    Liqiu => "立秋"
    Chushu => "处暑"
    Bailu => "白露"
    Qiufen => "秋分"
    Hanlu => "寒露"
    Shuangjiang => "霜降"
    Lidong => "立冬"
    Xiaoxue => "小雪"
    Daxue => "大雪"
    Dongzhi => "冬至"
  }
}

///|
/// Returns the English name of this Solar Term (e.g. `"Qingming (Pure Brightness)"`).
pub fn SolarTerm::name_en(self : SolarTerm) -> String {
  match self {
    Xiaohan => "Minor Cold"
    Dahan => "Major Cold"
    Lichun => "Start of Spring"
    Yushui => "Rain Water"
    Jingzhe => "Awakening of Insects"
    Chunfen => "Spring Equinox"
    Qingming => "Qingming"
    Guyu => "Grain Rain"
    Lixia => "Start of Summer"
    Xiaoman => "Grain Buds"
    Mangzhong => "Grain in Ear"
    Xiazhi => "Summer Solstice"
    Xiaoshu => "Minor Heat"
    Dashu => "Major Heat"
    Liqiu => "Start of Autumn"
    Chushu => "End of Heat"
    Bailu => "White Dew"
    Qiufen => "Autumn Equinox"
    Hanlu => "Cold Dew"
    Shuangjiang => "Frost's Descent"
    Lidong => "Start of Winter"
    Xiaoxue => "Minor Snow"
    Daxue => "Major Snow"
    Dongzhi => "Winter Solstice"
  }
}

///|
pub impl Show for SolarTerm with fn output(self, logger) {
  logger.write_string(self.name_zh())
}

///|
/// Returns all 24 Solar Terms in calendar order within a Gregorian year (Jan -> Dec).
pub fn all_solar_terms() -> Array[SolarTerm] {
  [
    Xiaohan,
    Dahan,
    Lichun,
    Yushui,
    Jingzhe,
    Chunfen,
    Qingming,
    Guyu,
    Lixia,
    Xiaoman,
    Mangzhong,
    Xiazhi,
    Xiaoshu,
    Dashu,
    Liqiu,
    Chushu,
    Bailu,
    Qiufen,
    Hanlu,
    Shuangjiang,
    Lidong,
    Xiaoxue,
    Daxue,
    Dongzhi,
  ]
}

///|
/// Returns `(month, c20_x10000, c21_x10000, pre_leap_day)` astronomical Shou-Xing constants
/// scaled by 10,000 for exact fixed-point integer calculation over `1970..2099`.
fn solar_term_params(term : SolarTerm) -> (Int32, Int32, Int32, Bool) {
  match term {
    Xiaohan => (1, 61100, 54055, true)
    Dahan => (1, 208400, 201200, true)
    Lichun => (2, 46295, 38700, true)
    Yushui => (2, 194599, 187300, true)
    Jingzhe => (3, 63826, 56300, false)
    Chunfen => (3, 214155, 206460, false)
    Qingming => (4, 55900, 48100, false)
    Guyu => (4, 208880, 201000, false)
    Lixia => (5, 63180, 55200, false)
    Xiaoman => (5, 218600, 210400, false)
    Mangzhong => (6, 65000, 56780, false)
    Xiazhi => (6, 222000, 213700, false)
    Xiaoshu => (7, 79280, 71080, false)
    Dashu => (7, 236500, 228300, false)
    Liqiu => (8, 83500, 75000, false)
    Chushu => (8, 239500, 231300, false)
    Bailu => (9, 84400, 76460, false)
    Qiufen => (9, 238220, 230420, false)
    Hanlu => (10, 90980, 83180, false)
    Shuangjiang => (10, 242180, 234380, false)
    Lidong => (11, 82180, 74380, false)
    Xiaoxue => (11, 230800, 223600, false)
    Daxue => (12, 79000, 71800, false)
    Dongzhi => (12, 226000, 219400, false)
  }
}

///|
/// Computes the Gregorian `Date` of `term` in `year` (`1970..2099`) using fixed-point
/// astronomical solar-longitude constants (Purple Mountain Observatory / Shou-Xing formula).
pub fn solar_term_date(
  year : Int32,
  term : SolarTerm,
) -> Result[Date, CronError] {
  if year < 1970 || year > 2099 {
    return Err(
      InvalidDateTime(
        "solar term calculation supports years 1970..2099, got \{year}",
      ),
    )
  }
  let (month, c20, c21, pre_leap) = solar_term_params(term)
  let (y, c) = if year <= 2000 {
    (year - 1900, c20)
  } else {
    (year - 2000, c21)
  }
  let leap_sub = if pre_leap { (y - 1) / 4 } else { y / 4 }
  let mut day = (y * 2422 + c) / 10000 - leap_sub
  // Known 1-day astronomical edge adjustments
  if year == 2026 && term == Yushui {
    day -= 1
  }
  if year == 2084 && term == Chunfen {
    day += 1
  }
  if year == 2019 && term == Xiaohan {
    day -= 1
  }
  if year == 2021 && term == Dongzhi {
    day -= 1
  }
  Date::new(year, month, day)
}

///|
/// Returns `Some(term)` if `date` (`1970..2099`) falls on one of the 24 Chinese Solar Terms.
pub fn solar_term_on(date : Date) -> SolarTerm? {
  if date.year < 1970 || date.year > 2099 {
    return None
  }
  for t in all_solar_terms() {
    let (m, _, _, _) = solar_term_params(t)
    if m == date.month {
      match solar_term_date(date.year, t) {
        Ok(d) if d == date => return Some(t)
        _ => ()
      }
    }
  }
  None
}

///|
/// Builds a Chinese statutory solar + astronomical **Qingming (`清明节`)** holiday calendar
/// for `year` (`1970..2099`), automatically computing whether Qingming falls on April 4 or April 5.
pub fn HolidayCalendar::cn_with_qingming(year : Int32) -> HolidayCalendar {
  let cal = HolidayCalendar::cn_fixed()
  match solar_term_date(year, Qingming) {
    Ok(qm) => cal.add_date(qm)
    Err(_) => cal
  }
}
