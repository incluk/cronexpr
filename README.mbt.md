# incluk/cronexpr

[![CI Check](https://github.com/incluk/cronexpr/actions/workflows/stable_check.yml/badge.svg)](https://github.com/incluk/cronexpr/actions/workflows/stable_check.yml)
[![Browser Studio](https://github.com/incluk/cronexpr/actions/workflows/pages.yml/badge.svg)](https://incluk.github.io/cronexpr/)
[![mooncakes.io](https://img.shields.io/badge/mooncakes.io-v0.2.0-6d28d9)](https://mooncakes.io/docs/incluk/cronexpr)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

一个纯 [MoonBit](https://www.moonbitlang.com) 编写、零外部依赖的高性能生产级 **Cron 编译器前端（形式化 `CronAst` 与常量折叠）、硬件位掩码加速调度引擎、零依赖 IANA 夏令时（DST）引擎、二十四节气与中国调休节假日顺延、9 方言双向互转、有状态运行时与 `wasm-gc` 可视化工作台**，全面支持 **Wasm-GC / Wasm / JS / Native** 编译目标。

- **GitHub 仓库**: [https://github.com/incluk/cronexpr](https://github.com/incluk/cronexpr)
- **包管理仓库 (mooncakes.io)**: [incluk/cronexpr on mooncakes.io](https://mooncakes.io/docs/incluk/cronexpr) (`v0.2.0`)
- **在线 Browser Studio**: [https://incluk.github.io/cronexpr/](https://incluk.github.io/cronexpr/)（支持 `#expr=...` 永久分享链接，或本地直接打开 `web/index.html`）
- **开源许可证**: [Apache-2.0](LICENSE)（OSI 认可开源许可证，100% 原创零第三方依赖实现）

## 项目目标

在后端服务、云原生调度（Kubernetes / AWS EventBridge / Linux `systemd`）、CI/CD 流水线、金融政企批处理以及前端排期配置台中，Cron 定时规则往往面临**方言碎片化、缺乏上线前编译器级静态风控、跨半球 IANA 夏令时跳变（Spring-Forward Gap / Fall-Back Fold）与本土节气/调休节假日处理困难、多任务同秒惊群冲突**等痛点。

`incluk/cronexpr` 旨在为 MoonBit 生态提供一套**零外部依赖、单次触发计算约 `191 ns`、跨全目标（Wasm-GC/Wasm/JS/Native）一致运行**的工业级定时编译、调度与日历基础设施。

## 系统架构

```mermaid
flowchart LR
  A["9-Dialect Input & Crontab"] --> B["Lexer & DiagnosticSpan (^~)"]
  B --> C["Formal CronAst & Constant Folding"]
  C --> D["UInt64 Bitmask (ctz/clz) & Day-Jump Engine"]
  D --> E["Rule-Based IANA DST & 24 Solar Terms / CN Makeup Calendar"]
  D --> F["9-Dialect Bidirectional Exporters (RRULE / systemd / AWS / K8s / .ics)"]
  D --> G["Stateful CronRuntime, 6-Rule Linter, DAG & FinOps"]
  E --> H["Zero-Import wasm-gc Browser Studio & @argparse CLI"]
  F --> H
  G --> H
```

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

# 编译器前端：输出形式化 CronAst S-Expression 与常量折叠/区间合并结果
moon run cmd/main -- ast "0-59/1 9-12,11-15 5-5 JAN-MAR MON#2"

# 自动识别 9 大方言（POSIX / Quartz / AWS EventBridge / RRULE / systemd / Jenkins H / 中英文自然语言）
moon run cmd/main -- auto "cron(30 9 ? * 2-6 *)"
moon run cmd/main -- auto "每工作日 09:00"

# 静态隐患检查与 CI 严格门禁（--strict 发现隐患时返回非零退出码；语法错误输出编译器级 ^~ 列号定位）
moon run cmd/main -- lint --strict "0 9 15 * 1"
moon run cmd/main -- parse "0 25 * * *"

# 结合零依赖 IANA 夏令时时区（自动跳过北美夏令时 02:30 空洞）或中国二十四节气清明节顺延计算下次触发
moon run cmd/main -- next --tz "America/New_York" "30 2 * * *" 2027-03-14T01:00:00 3
moon run cmd/main -- next --holiday cn_qingming "0 9 * * *" 2027-04-04T10:00:00 3

# 一键导出标准 .ics 日历文件或 Kubernetes CronJob YAML 清单到磁盘
moon run cmd/main -- export -f ics --name "Daily Standup" -n 10 "0 9 * * MON-FRI" > standup.ics
moon run cmd/main -- export -f k8s --name "db-backup" --image "postgres:16" "0 2 * * *" > cronjob.yaml

# 渲染终端 ASCII 月度触发日历、7x24 周热力图与逐字段诊断表
moon run cmd/main -- calendar "0 9 * * MON-FRI" 2027 1
moon run cmd/main -- heatmap "*/15 9-11 * * MON-FRI" 2026-12-21
moon run cmd/main -- explain "0 10 ? * MON#2"

# 运行完整 48 大真实工程场景演示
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

  // 2. 编译器形式化 CronAst 与代数常量折叠 / 相邻区间合并
  let ast = @cronexpr.parse_ast("0-59/1 9-12,11-15 * * *").unwrap()
  assert_eq(ast.fold_constants().pretty_print(), "* 9-15 * * *")

  // 3. 9 方言万能双向解析：AWS EventBridge <-> RFC 5545 RRULE <-> systemd
  let (_, from_aws) = @cronexpr.parse_auto("cron(30 9 ? * 2-6 *)").unwrap()
  let (_, from_rr) = @cronexpr.parse_auto(
    "RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;BYHOUR=9;BYMINUTE=30",
  ).unwrap()
  assert_true(from_aws.equivalent(from_rr))
  assert_eq(from_aws.to_canonical_string(), "30 9 * * 1-5")

  // 4. 零依赖 IANA 夏令时引擎：2027-03-14 美东 Spring-Forward 跳变日 02:30 不存在
  let ny = @cronexpr.IanaZone::parse("America/New_York").unwrap()
  let daily_230 = @cronexpr.parse("30 2 * * *").unwrap()
  let pre_gap_utc = @cronexpr.DateTime::new(2027, 3, 14, 6, 0).unwrap()
  let (_, skipped) = daily_230.next_in_iana(pre_gap_utc, ny).unwrap()
  assert_eq(skipped.format(), "2027-03-15T02:30:00-04:00")
  let (_, shifted) = daily_230
    .next_in_iana(
      pre_gap_utc,
      ny,
      gap_policy=@cronexpr.DstGapPolicy::ShiftForward,
    )
    .unwrap()
  assert_eq(shifted.format(), "2027-03-14T03:00:00-04:00")

  // 5. 二十四节气天文定气法（清明节）+ 中国周末调休补班日历
  let qm_2027 = @cronexpr.solar_term_date(2027, @cronexpr.SolarTerm::Qingming).unwrap()
  assert_eq((qm_2027.month, qm_2027.day), (4, 5))
  let makeup_sat = @cronexpr.Date::new(2026, 10, 10).unwrap()
  let cal = @cronexpr.HolidayCalendar::cn_with_qingming(2027).add_makeup_workday(
    makeup_sat,
  )
  assert_true(cal.is_holiday(qm_2027))
  assert_true(cal.is_business_day(makeup_sat))
}
```

## 核心能力矩阵

| 模块 | 文件 | 核心功能 |
| --- | --- | --- |
| **形式化 AST 与常量折叠** | `ast.mbt` / `caret.mbt` | 完整代数语法树 `CronAst` / `FieldAst` / `FieldExpr`、Lisp S-Expression 导出（`to_sexpr`）、常量折叠与相邻区间合并优化器（`fold_constants`）、`rustc`/`moonc` 风格行列号 `^~` 错误定位 |
| **位掩码解析与加速引擎** | `cronexpr.mbt` / `field.mbt` | 5/6/7 字段 Quartz（含年份）、13 种 `@` 宏、Quartz 扩展语法（`L`/`L-n`/`LW`/`nW`/`dL`/`d#n`）、`UInt64` 位掩码 `ctz`/`clz` $O(1)$ 查找与跨日跳跃、`matches`/`next`/`next_n`/`prev`/`prev_n` |
| **零依赖 IANA 夏令时引擎** | `iana_tz.mbt` / `timezone.mbt` | 内置北美/欧洲/英国/亚洲/澳新 14 大核心 IANA 时区夏令时转换规则，精确区分 `Unambiguous` / `SpringForwardGap`（支持 `SkipGap` 与 `ShiftForward`） / `FallBackFold`（防重复触发） |
| **二十四节气与中国调休** | `solar_terms.mbt` / `calendar.mbt` | 定点天文黄经算法计算 `1970..2099` **二十四节气**（精准定位清明节 `4月4日/5日` 浮动法定假日 `cn_with_qingming`）、**中国周末调休补班（`add_makeup_workday`）**、美国联邦浮动假日与维护黑窗 |
| **9 方言双向智能转换** | `detect.mbt` / `dialect.mbt` / `ical.mbt` / `rrule_parse.mbt` / `systemd.mbt` / `systemd_parse.mbt` | `parse_auto` 自动识别 9 种格式；支持 **POSIX / GitHub Actions / Spring 6 / Quartz 6&7 / AWS EventBridge / RFC 5545 `RRULE` / Linux `systemd OnCalendar=`** 双向互转，以及 `.ics` 日历与 Kubernetes `CronJob` YAML 导出 |
| **有状态 Tick 运行时** | `runtime.mbt` / `iter.mbt` / `recovery.mbt` | 可嵌入事件循环的 `CronRuntime`（支持 `tick`、`next_wakeup`、退避重试 `report_failure`、宕机漏跑恢复策略与崩溃安全的 `export_snapshot`/`import_snapshot`）；流式 `CronIter` / `FilteredCronIter` |
| **静态 Linter、优化与风控** | `lint.mbt` / `optimize.mbt` / `dst.mbt` / `quota.mbt` / `overlap.mbt` / `complexity.mbt` | 6 类生产隐患检查与 0–100 `health_score`、表达式自动化简、夏令时 `01:00–03:59` 跳变审计、任务自重入并发预测、配额防刷与多租户风险分级 |
| **集群治理、DAG 与 FinOps** | `schedule.mbt` / `jitter.mbt` / `stagger.mbt` / `dag.mbt` / `sla.mbt` / `cost.mbt` / `gaps.mbt` / `dedup.mbt` | 同秒惊群冲突检测、确定性 FNV-1a Jitter、微服务零冲突自动错峰、Jenkins `H` 散列展开、ETL `ScheduleDag` 拓扑与倒挂审计、安全维护空闲槽查找、万分比 SLA 模拟、微单位 FinOps 预算估算 |
| **交互式 `wasm-gc` Studio 与 `@argparse` CLI** | `cmd/web_bridge/` / `web/index.html` / `cli.mbt` | 零宿主导入的 **`wasm-gc` 二进制直驱**（`web/cronexpr.wasm` + 本地 `file://` JS 回退）、`CronAst` S-Expr 检视器、IANA 夏令时选择、`#expr=...` URL 永久链接、SVG 24h 泳道冲突图与一键下载 `.ics`/`k8s.yaml`/`audit.md` |

完整 API 速查请见 [docs/API.md](docs/API.md)，更新日志请见 [CHANGELOG.md](CHANGELOG.md)，贡献流程请见 [CONTRIBUTING.md](CONTRIBUTING.md)。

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
moon test --target all         # 在 Wasm-GC / Wasm / JS / Native 全目标运行 99 项单元+性质+差分+Doctest 测试
moon test --target all --release
moon bench --release           # 运行性能基准测试
moon package                   # 验证 mooncakes.io 发布归档包
```

## 开源协议

本项目基于 OSI 认可的 [Apache-2.0](LICENSE) 许可证开源。
