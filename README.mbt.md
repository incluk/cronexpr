# incluk/cronexpr

一个纯 MoonBit 编写、零外部依赖的高性能生产级 **Cron 表达式解析、静态检查、跨时区调度、节假日/调休顺延、双向多方言互转、有状态运行时与可视化分析引擎**，可编译至 **Wasm-GC / Wasm / JS / Native** 目标。

## 性能基准 (`moon bench --release`)

基于 64 位硬件位掩码（`UInt64` `ctz`/`clz` $O(1)$ 查找）与 DOM/DOW 跨日跳跃加速：

| 基准项 | 平均耗时 | 吞吐表现 |
| --- | --- | --- |
| 解析 3 条复杂表达式（5字段 + Quartz `#` + 7字段年份） | `14.90 µs` | ~200,000 次解析/秒 |
| 计算连续 100 次工作日触发（`*/15 9-17 * * MON-FRI`） | `19.13 µs` | **~191 ns/次（>520 万次触发/秒）** |
| 跨 40+ 年搜索 10 次闰年 `2月29日`（`0 0 29 2 *`） | `5.47 µs` | **~547 ns/次闰年定位** |
| 4 任务 24 小时合并时间线 + 同秒并发冲突检测 | `44.88 µs` | 亚毫秒级集群排期审计 |

## 核心能力矩阵

| 模块 | 文件 | 核心功能 |
| --- | --- | --- |
| **位掩码解析与加速引擎** | `cronexpr.mbt` / `field.mbt` | 5/6/7 字段 Quartz（含年份）、13 种 `@` 宏、Quartz 扩展语法（`L`/`L-n`/`LW`/`nW`/`dL`/`d#n`）、`UInt64` 位掩码 $O(1)$ 查找与跨日跳跃、`matches`/`next`/`next_n`/`prev`/`prev_n` |
| **9 方言双向智能转换** | `detect.mbt` / `dialect.mbt` / `ical.mbt` / `rrule_parse.mbt` / `systemd.mbt` / `systemd_parse.mbt` | `parse_auto` 自动识别 9 种格式；支持 **POSIX / GitHub Actions / Spring 6 / Quartz 6&7 / AWS EventBridge / RFC 5545 `RRULE` / Linux `systemd OnCalendar=`** 双向互转，以及 `.ics` 日历与 Kubernetes `CronJob` YAML 导出 |
| **节假日、中国调休与时区** | `calendar.mbt` / `timezone.mbt` / `iso8601.mbt` / `window.mbt` | Howard Hinnant $O(1)$ Unix 时间戳互转、ISO-8601 解析、`ZonedDateTime` 跨时区调度；`HolidayCalendar` 支持**中国周末调休补班（`add_makeup_workday`）**、美国联邦浮动假日（`us_federal`）与维护黑窗过滤 |
| **有状态 Tick 运行时** | `runtime.mbt` / `iter.mbt` / `recovery.mbt` | 可嵌入事件循环的 `CronRuntime`（支持 `tick`、`next_wakeup`、指数退避重试 `report_failure`、宕机漏跑恢复策略与崩溃安全的 `export_snapshot`/`import_snapshot`）；流式 `CronIter` / `FilteredCronIter` |
| **静态 Linter、优化与风控** | `lint.mbt` / `optimize.mbt` / `dst.mbt` / `quota.mbt` / `overlap.mbt` / `complexity.mbt` | 6 类生产隐患检查与 0–100 `health_score`、表达式自动化简、夏令时 `01:00–03:59` 跳变审计、任务自重入并发预测、配额防刷与多租户风险分级 |
| **集群治理、DAG 与 FinOps** | `schedule.mbt` / `jitter.mbt` / `stagger.mbt` / `dag.mbt` / `sla.mbt` / `cost.mbt` / `gaps.mbt` / `dedup.mbt` | 同秒惊群冲突检测、确定性 FNV-1a Jitter、微服务零冲突自动错峰、Jenkins `H` 散列展开、ETL `ScheduleDag` 拓扑与倒挂审计、安全维护空闲槽查找、万分比 SLA 模拟、微单位 FinOps 预算估算、重复排期去重 |
| **交互式 Web Studio 与 CLI** | `cmd/web_bridge/` / `web/index.html` / `playground_api.mbt` / `cli.mbt` | 通过 `foreign_library` 编译真实 MoonBit 引擎至 `web/cronexpr_engine.js`，驱动三标签页浏览器排期工作台；内置纯函数 CLI 分发器、ASCII 月历网格与 7×24 周热力图 |

完整 API 索引请查阅 [docs/API.md](docs/API.md)，贡献规范请查阅 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 编译器验证示例 (Doctest)

```mbt check
///|
test "readme quickstart doctest" {
  // 1. Quartz 扩展语法解析与双语自然语言描述
  let expr = @cronexpr.parse("0 10 ? * MON#2").unwrap()
  assert_eq(expr.describe_zh(), "每月第 2 个周一 10:00 执行")
  assert_eq(expr.describe_en(), "At 10:00, on the 2nd Monday of the month")

  // 2. 万能双向解析：直接读入 AWS EventBridge / RFC 5545 RRULE / systemd / 中文自然语言
  let (_, from_aws) = @cronexpr.parse_auto("cron(30 9 ? * 2-6 *)").unwrap()
  let (_, from_rr) = @cronexpr.parse_auto(
    "RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;BYHOUR=9;BYMINUTE=30",
  ).unwrap()
  assert_true(from_aws.equivalent(from_rr))
  assert_eq(from_aws.to_canonical_string(), "30 9 * * 1-5")

  // 3. 中国调休补班日历：周末标记为调休工作日后正常识别为工作日
  let makeup_sat = @cronexpr.Date::new(2026, 10, 10).unwrap()
  let cal = @cronexpr.HolidayCalendar::cn_fixed().add_makeup_workday(makeup_sat)
  assert_true(cal.is_business_day(makeup_sat))
}
```

## 快速开始

```bash
moon test                      # 运行全部单元测试 + 差分预言机 + README Doctest
moon test --target all         # 跨 Wasm-GC / Wasm / JS 全目标测试
moon bench --release           # 运行性能基准测试
moon run cmd/main              # 运行 44 大真实工程场景演示
moon build --target js --release
```

直接用浏览器打开 `web/index.html` 即可体验由编译后的真实 MoonBit JS 引擎驱动的交互式排期与 Crontab 冲突审计工作台。

## 开源协议

本项目基于 [Apache-2.0](LICENSE) 协议开源。
