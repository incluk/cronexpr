# incluk/cronexpr

一个纯 MoonBit 编写、零外部依赖的生产级 **Cron 表达式解析、静态检查、跨时区调度、节假日顺延、多任务冲突检测、负载分析与自然语言互转引擎**，可编译至 Wasm / JS / Native 目标。

## 核心能力矩阵

| 模块 | 文件 | 核心功能 |
| --- | --- | --- |
| **核心解析与预测** | `cronexpr.mbt` / `field.mbt` | 5/6 字段及 **7 字段 Quartz（含年份）**、`@daily`/`@business_hours`/`@end_of_month` 等 13 种宏、Quartz 扩展语法（`L`/`L-n`/`LW`/`nW`/`dL`/`d#n`）、Vixie DOM/DOW 联合语义、`matches`/`next`/`next_n`/`prev`/`prev_n` |
| **规范化与等价比较** | `format.mbt` | `to_canonical_string`（区间与步长压缩）、5/6 字段互转、`equivalent` 语义等价判断 |
| **静态 Linter** | `lint.mbt` | 检测 6 类生产隐患（`E001` 不可能日期、`W001` 亚分钟高频、`W002` DOM+DOW 并集陷阱、`W003` 闰日仅 4 年触发、`I001` 宏简化、`I002` 规范化）与 0–100 `health_score` |
| **公历与跨时区引擎** | `datetime.mbt` / `timezone.mbt` / `iso8601.mbt` | Howard Hinnant $O(1)$ Unix 时间戳互转、ISO-8601 解析、`TimeZone` / `ZonedDateTime` 跨时区调度与无损换算 |
| **节假日与工作日历** | `calendar.mbt` | `HolidayCalendar`（内置中国/美国固定法定节假日及自定义日期）、`Skip` / `NextBusinessDay` / `PrevBusinessDay` 三种顺延策略 |
| **维护冻结窗口** | `window.mbt` | `TimeWindow` 维护黑窗/发版冻结期过滤（`next_outside_blackouts` / `next_n_outside_blackouts`） |
| **多任务调度与冲突检测** | `schedule.mbt` / `jitter.mbt` | `between`/`count_between`/`time_until_next`、多任务 `Scheduler`、`detect_conflicts` 同秒惊群检测、基于 FNV-1a 的确定性 `Jitter` 打散时间线 |
| **负载统计与直方图** | `analytics.mbt` | `analyze_window`（最小/最大/平均间隔与 24 小时分布）、月/年执行次数估算、CLI ASCII 直方图 |
| **配置差异审计** | `diff.mbt` | `CronDiff` 字段级语义对比、`summary_zh`/`summary_en`、`trigger_delta` 新增/移除触发点计算 |
| **Crontab 文件解析** | `crontab.mbt` | 解析完整 Unix `crontab -l`（环境变量、注释、逐行容错诊断）、一键转 `Scheduler` 与格式化回写 |
| **自然语言与双语描述** | `natural.mbt` / `describe.mbt` / `duration.mbt` | 中英文自然语言转 Cron（`from_natural`）、中英文人类可读描述（`describe_zh`/`describe_en`）、中英文倒计时（`countdown_zh`/`countdown_en`） |
| **构建器、预设与 JSON** | `builder.mbt` / `presets.mbt` / `export.mbt` | 流式类型安全 `CronBuilder`、常用运维预设函数、零依赖 JSON 导出（便于 Wasm/JS/API 集成） |
| **流式迭代器与宕机恢复** | `iter.mbt` / `recovery.mbt` | 有状态 `CronIter` / `CronRevIter` / `FilteredCronIter`；宕机漏跑恢复引擎 `recover_misfires`（`IgnoreMissed`/`FireOnceNow`/`FireAllMissed`） |
| **多平台方言与运维导出** | `dialect.mbt` / `systemd.mbt` | 兼容检查与一键转换（POSIX / GitHub Actions / Spring / Quartz 6&7 / AWS EventBridge）、Linux `systemd.timer` `OnCalendar=` 与 Kubernetes `CronJob` YAML 生成 |
| **可测试 CLI 引擎** | `cli.mbt` | 纯函数命令分发器 `run_cli`（支持 `parse`/`next`/`prev`/`lint`/`diff`/`natural`/`dialect`/`json`） |
| **RFC 5545 日历导出** | `ical.mbt` | `to_rrule()` 标准 RRULE 转换与 `to_ics_calendar()` `.ics` 日历导出（可导入 Google/Apple/飞书日历） |
| **重入并发与配额守卫** | `overlap.mbt` / `quota.mbt` | 任务耗时重入与峰值并发预测（`check_execution_overlap`）；每小时/每日/最小间隔防账单爆炸配额检查（`check_quota`） |
| **集合代数与月历可视化** | `setops.mbt` / `grid.mbt` | `CompositeSchedule`（并集 `Union` / 交集 `Intersection` / 差集 `Difference`）；终端 ASCII 月历网格渲染（`render_month_calendar`） |
| **Jenkins 哈希与 DAG 审计** | `hashed.mbt` / `dag.mbt` | Jenkins 风格 `H`/`H/n`/`H(a-b)` 确定性打散展开；`ScheduleDag` 拓扑排序、环检测与上下游完成时间倒挂审计 |
| **SRE SLA 与逐字段透视** | `sla.mbt` / `explain.mbt` | 故障窗口下的万分比 SLA 交付率模拟（`simulate_sla`）；逐字段结构化解析与 ASCII 诊断表（`explain().render_table()`） |
| **FinOps 成本与自动错峰** | `cost.mbt` / `stagger.mbt` | 精确微单位月/年 Serverless/CI 预算估算（`CostModel`）；微服务集群零冲突自动错峰求解器（`stagger_hourly`/`stagger_daily`/`stagger_interval`） |
| **周热力图、排行与配置加载** | `heatmap.mbt` / `rank.mbt` / `config.mbt` | 7×24 小时 ASCII 执行强度热力图；高频热点任务排行（`rank_by_frequency`）；INI/TOML 风格多任务配置一键加载 |
| **审计导出与多租户风控** | `audit.mbt` / `complexity.mbt` | 时间线导出为 CSV / Markdown / NDJSON；多租户 Cron 运行风险分级（`Low`/`Medium`/`High`/`Critical`） |
| **全球协作、模板与 Web 体验** | `meeting.mbt` / `template.mbt` / `web/index.html` | 跨时区公共工作时间查找与站会 Cron 推荐；`{{var}}` 参数化 Cron 模板引擎；独立交互式 Web Playground |
| **智能识别、空闲槽与 K8s 迁移** | `detect.mbt` / `gaps.mbt` / `migrate.mbt` | 7 种方言自动识别（含 AWS EventBridge 双向解析）；安全维护空闲窗口查找；传统 `crontab` 批量迁移为 Kubernetes `CronJob` YAML |
| **表达式优化、夏令时与去重** | `optimize.mbt` / `dst.mbt` / `dedup.mbt` | 表达式自动压缩与宏推荐（`optimize`）；夏令时 01:00–03:59 跳变风险审计（`check_dst_safety`）；语义重复任务聚合与 Jaccard 触发相似度 |

完整 API 索引请查阅 [docs/API.md](docs/API.md)，贡献规范请查阅 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 快速开始

### 1. 运行全部单元测试（80 项测试 + 压力与不变量测试）

```bash
moon test
moon test --release
```

### 2. 运行 40 大场景演示程序

```bash
moon run cmd/main
```

### 3. 多目标编译验证（Wasm / JS）

```bash
moon build --target wasm-gc
moon build --target js
```

### 3. 代码示例

```moonbit nocheck
// 解析 Quartz 扩展语法并输出中英文说明
let expr = @cronexpr.parse("0 10 ? * MON#2").unwrap()
println(expr.describe_zh()) // 每月第 2 个周一 10:00 执行
println(expr.describe_en()) // At 10:00, on the 2nd Monday of the month

// 静态检查与健康评分
let risky = @cronexpr.parse("0 9 15 * 1").unwrap()
println(risky.health_score()) // 触发 W002 DOM+DOW 并集陷阱提醒

// 节假日顺延调度
let cal = @cronexpr.HolidayCalendar::cn_fixed()
let base = @cronexpr.DateTime::parse_iso8601("2026-12-25T00:00:00").unwrap()
let next_run = @cronexpr.parse("0 9 1 * *").unwrap()
  .next_with_calendar(base, cal, @cronexpr.NextBusinessDay)

// 中英文自然语言直接生成 Cron
let cron = @cronexpr.from_natural("每工作日 09:00").unwrap()
```

## 开源协议

本项目基于 [Apache-2.0](LICENSE) 协议开源。
