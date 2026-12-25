# Security Policy

## Scope

`incluk/cronexpr` is a pure, zero-dependency MoonBit library that performs no file I/O, network I/O, or shell execution.

### Built-in Safety Guardrails
- Bounded search horizons (`1970..2999`) prevent infinite loops on impossible dates (e.g. `0 0 30 2 *`).
- All range queries (`between`, `timeline`, `simulate_sla`, `check_quota`, `analyze_window`) enforce explicit `limit` caps to prevent unbounded memory allocations on untrusted input.
- `QuotaPolicy::check_quota` and `CronExpr::assess_risk` are provided to help multi-tenant platforms reject abusive high-frequency schedules before execution.

## Reporting a Vulnerability

If you discover a denial-of-service edge case, panic on untrusted Cron input, or calendar calculation bug, please open an issue on [GitHub](https://github.com/incluk/cronexpr/issues) with a minimal reproducing expression.
