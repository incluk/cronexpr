///|
/// Structured error type returned when parsing Cron expressions, time zones,
/// or constructing dates.
#derive(Eq, Debug)
pub(all) enum CronError {
  EmptyExpression
  InvalidFieldCount(Int32)
  InvalidFieldValue(String, String)
  OutOfRange(String, Int32, Int32, Int32)
  InvalidStep(String, Int32)
  InvalidRange(String, Int32, Int32)
  InvalidDateTime(String)
  InvalidTimeZone(String)
  DuplicateJob(String)
}

///|
pub impl Show for CronError with fn output(self, logger) {
  match self {
    EmptyExpression => logger.write_string("cron expression cannot be empty")
    InvalidFieldCount(n) =>
      logger.write_string(
        "invalid field count: expected 5, 6, or 7 fields, got \{n}",
      )
    InvalidFieldValue(field, token) =>
      logger.write_string("invalid value '\{token}' in \{field} field")
    OutOfRange(field, value, min, max) =>
      logger.write_string(
        "value \{value} out of range [\{min}, \{max}] in \{field} field",
      )
    InvalidStep(field, step) =>
      logger.write_string(
        "invalid step \{step} in \{field} field (must be > 0)",
      )
    InvalidRange(field, start, end) =>
      logger.write_string(
        "invalid range \{start}-\{end} in \{field} field (start > end)",
      )
    InvalidDateTime(msg) => logger.write_string("invalid datetime: \{msg}")
    InvalidTimeZone(msg) => logger.write_string("invalid timezone: \{msg}")
    DuplicateJob(name) => logger.write_string("duplicate job name: '\{name}'")
  }
}
