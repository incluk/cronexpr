# incluk/cronexpr

一个纯 [MoonBit](https://www.moonbitlang.com) 编写、零外部依赖的高性能生产级 **Cron 表达式解析、静态检查、跨时区调度、节假日/调休顺延、9 方言双向互转、有状态运行时与可视化分析引擎**，全面支持 **Wasm-GC / Wasm / JS / Native** 编译目标。

- **GitHub 仓库**: [https://github.com/incluk/cronexpr](https://github.com/incluk/cronexpr)
- **包管理仓库 (mooncakes.io)**: [incluk/cronexpr on mooncakes.io](https://mooncakes.io/docs/incluk/cronexpr) (`v0.1.1`)
- **在线 Browser Studio**: [https://incluk.github.io/cronexpr/](https://incluk.github.io/cronexpr/)（或直接本地打开 `web/index.html`）
- **开源许可证**: [Apache-2.0](LICENSE)（OSI 认可开源许可证，100% 原创零第三方依赖实现）

## 项目目标

在后端服务、云原生调度（Kubernetes / AWS EventBridge / Linux `systemd`）、CI/CD 流水线、金融政企批处理以及前端排期配置台中，Cron 定时规则往往面临**方言碎片化、缺乏上线前静态风控、跨时区与本土调休节假日处理困难、多任务同秒惊群冲突**等痛点。

`incluk/cronexpr` 旨在为 MoonBit 生态提供一套**零外部依赖、单次触发计算约 `191 ns`、跨全目标（Wasm/JS/Native）一致运行**的工业级定时调度与日历基础组件。

## 安装方式

### 1. 作为依赖库安装（推荐）

在已有 MoonBit 项目根目录执行（工具链要求：`moonc >= 1.0.0-rc3`）：

```bash
moon add incluk/cronexpr
```

然后在需要使用本库的包配置 `moon.pkg` 中导入：

```moonbit nocheck
///|
import {
  "incluk/cronexpr",
}
```

### 2. 从源码克隆与构建

```bash
git clone https://github.com/incluk/cronexpr.git
cd cronexpr
moon check --deny-warn
moon build --target wasm-gc --release
moon build --target js --release
```

## 使用方法与可复现示例

### 1. 最小可运行示例 (`examples/quickstart`)

```bash
moon run examples/quickstart
```

### 2. 命令行工具用法 (`cmd/main`)

```bash
# 查看 CLI 帮助菜单与版本（基于官方 @argparse 声明式构建）
moon run cmd/main -- --help
moon run cmd/main -- --version

# 自动识别 9 大方言（POSIX / Quartz / AWS EventBridge / RRULE / systemd / Jenkins H / 中英文自然语言）
moon run cmd/main -- auto "cron(30 9 ? * 2-6 *)"
moon run cmd/main -- auto "每工作日 09:00"

# 静态隐患检查与 CI 严格门禁（--strict 发现隐患时返回非零退出码；语法错误输出编译器级 ^~ 列号定位）
moon run cmd/main -- lint --strict "0 9 15 * 1"
moon run cmd/main -- parse "0 25 * * *"

# 结合中国法定节假日顺延或指定时区预测下次触发时刻
moon run cmd/main -- next --holiday cn "0 9 1 * *" 2026-12-25T00:00:00 3
moon run cmd/main -- next --tz "+08:00" "0 9 * * MON-FRI" 2026-12-24T08:00:00 3

# 一键导出标准 .ics 日历文件或 Kubernetes CronJob YAML 清单到磁盘
moon run cmd/main -- export -f ics --name "Daily Standup" -n 10 "0 9 * * MON-FRI" > standup.ics
moon run cmd/main -- export -f k8s --name "db-backup" --image "postgres:16" "0 2 * * *" > cronjob.yaml

# 渲染终端 ASCII 月度触发日历、7x24 周热力图与逐字段诊断表
moon run cmd/main -- calendar "0 9 * * MON-FRI" 2027 1
moon run cmd/main -- heatmap "*/15 9-11 * * MON-FRI" 2026-12-21
moon run cmd/main -- explain "0 10 ? * MON#2"

# 运行完整 44 大真实工程场景演示
moon run cmd/main
```

### 3. 代码库 API 示例（编译器自动验证 Doctest）

```mbt check
///|
test "readme quickstart doctest" {
  // 1. Quartz 扩展语法解析与双语自然语言描述
  let expr = @cronexpr.parse("0 10 ? * MON#2").unwrap()
  assert_eq(expr.describe_zh(), "每月第 2 个周一 10:00 执行")
  assert_eq(expr.describe_en(), "At 10:00, on the 2nd Monday of the month")

  // 2. 9 方言万能双向解析：AWS EventBridge <-> RFC 5545 RRULE <-> systemd
  let (_, from_aws) = @cronexpr.parse_auto("cron(30 9 ? * 2-6 *)").unwrap()
  let (_, from_rr) = @cronexpr.parse_auto(
    "RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;BYHOUR=9;BYMINUTE=30",
  ).unwrap()
  assert_true(from_aws.equivalent(from_rr))
  assert_eq(from_aws.to_canonical_string(), "30 9 * * 1-5")

  // 3. 中国法定节假日 + 周末调休补班日历（调休周六正常识别为工作日）
  let makeup_sat = @cronexpr.Date::new(2026, 10, 10).unwrap()
  let cal = @cronexpr.HolidayCalendar::cn_fixed().add_makeup_workday(makeup_sat)
  assert_true(cal.is_business_day(makeup_sat))
}
```

## 核心能力矩阵

| 模块 | 文件 | 核心功能 |
| --- | --- | --- |
| **位掩码解析与加速引擎** | `cronexpr.mbt` / `field.mbt` | 5/6/7 字段 Quartz（含年份）、13 种 `@` 宏、Quartz 扩展语法（`L`/`L-n`/`LW`/`nW`/`dL`/`d#n`）、`UInt64` 位掩码 $O(1)$ 查找与跨日跳跃、`matches`/`next`/`next_n`/`prev`/`prev_n` |
| **9 方言双向智能转换** | `detect.mbt` / `dialect.mbt` / `ical.mbt` / `rrule_parse.mbt` / `systemd.mbt` / `systemd_parse.mbt` | `parse_auto` 自动识别 9 种格式；支持 **POSIX / GitHub Actions / Spring 6 / Quartz 6&7 / AWS EventBridge / RFC 5545 `RRULE` / Linux `systemd OnCalendar=`** 双向互转，以及 `.ics` 日历与 Kubernetes `CronJob` YAML 导出 |
| **节假日、中国调休与时区** | `calendar.mbt` / `timezone.mbt` / `iso8601.mbt` / `window.mbt` | Howard Hinnant $O(1)$ Unix 时间戳互转、ISO-8601 解析、`ZonedDateTime` 跨时区调度；`HolidayCalendar` 支持**中国周末调休补班（`add_makeup_workday`）**、美国联邦浮动假日（`us_federal`）与维护黑窗过滤 |
| **有状态 Tick 运行时** | `runtime.mbt` / `iter.mbt` / `recovery.mbt` | 可嵌入事件循环的 `CronRuntime`（支持 `tick`、`next_wakeup`、退避重试 `report_failure`、宕机漏跑恢复策略与崩溃安全的 `export_snapshot`/`import_snapshot`）；流式 `CronIter` / `FilteredCronIter` |
| **静态 Linter、优化与风控** | `lint.mbt` / `optimize.mbt` / `dst.mbt` / `quota.mbt` / `overlap.mbt` / `complexity.mbt` | 6 类生产隐患检查与 0–100 `health_score`、表达式自动化简、夏令时 `01:00–03:59` 跳变审计、任务自重入并发预测、配额防刷与多租户风险分级 |
| **集群治理、DAG 与 FinOps** | `schedule.mbt` / `jitter.mbt` / `stagger.mbt` / `dag.mbt` / `sla.mbt` / `cost.mbt` / `gaps.mbt` / `dedup.mbt` | 同秒惊群冲突检测、确定性 FNV-1a Jitter、微服务零冲突自动错峰、Jenkins `H` 散列展开、ETL `ScheduleDag` 拓扑与倒挂审计、安全维护空闲槽查找、万分比 SLA 模拟、微单位 FinOps 预算估算、重复排期去重 |
| **交互式 `wasm-gc` Studio 与 `@argparse` CLI** | `cmd/web_bridge/` / `web/index.html` / `caret.mbt` / `cli.mbt` | 零宿主导入的 **`wasm-gc` 二进制直驱**（`web/cronexpr.wasm`，兼备本地 `file://` JS 回退）、SVG 24h 泳道冲突图与密度柱状图、一键下载 `.ics`/`k8s.yaml`/`audit.md`；官方 `@argparse` CLI 与 `rustc`/`moonc` 风格行列号 `^~` 错误定位 |

完整 API 速查请见 [docs/API.md](docs/API.md)，贡献流程请见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 性能基准 (`moon bench --release`)

| 基准项 | 平均耗时 | 吞吐表现 |
| --- | --- | --- |
| 解析 3 条复杂表达式（5字段 + Quartz `#` + 7字段年份） | `14.90 µs` | ~200,000 次解析/秒 |
| 计算连续 100 次工作日触发（`*/15 9-17 * * MON-FRI`） | `19.13 µs` | **~191 ns/次（>520 万次触发/秒）** |
| 跨 40+ 年搜索 10 次闰年 `2月29日`（`0 0 29 2 *`） | `5.47 µs` | **~547 ns/次闰年定位** |
| 4 任务 24 小时合并时间线 + 同秒并发冲突检测 | `44.88 µs` | 亚毫秒级集群排期审计 |

## 完整复现与测试流程

```bash
moon check --deny-warn         # 严格零警告类型与语法检查
moon test --target all         # 在 Wasm-GC / Wasm / JS 全目标运行 92 项单元+差分+Doctest 测试
moon test --target all --release
moon bench --release           # 运行性能基准测试
moon package                   # 验证 mooncakes.io 发布归档包
```

## 开源协议

本项目基于 OSI 认可的 [Apache-2.0](LICENSE) 许可证开源。
