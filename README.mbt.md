# cronexpr

一个纯 MoonBit 编写、零外部依赖的生产级 **Cron 表达式解析、校验、跨时区调度、多任务冲突检测与中英文可读描述引擎**，适用于后端任务调度、CI/CD 触发器、运维巡检、配置校验、账单/配额估算以及 Wasm/JS 前端排期预览等场景。

## 核心特性

### 1. 完整标准 + Quartz 企业级扩展语法
- 标准 **5 字段**（`分 时 日 月 周`）与扩展 **6 字段**（`秒 分 时 日 月 周`）
- 通配符 `*` / `?`、列表 `,`、范围 `-`、步长 `/`（如 `*/5`、`1-30/2`、`5/10`）
- 英文缩写：月份 `JAN`–`DEC`、星期 `SUN`–`SAT`（大小写不敏感，周日兼容 `0` 与 `7`）
- 常用宏：`@yearly`、`@annually`、`@monthly`、`@weekly`、`@daily`、`@midnight`、`@hourly`
- **Quartz 扩展语法**：
  - `L` / `L-n`：每月最后一天 / 倒数第 `n+1` 天（如 `0 23 L * *`）
  - `LW`：每月最后一个工作日（周一至周五）
  - `nW`：最接近每月 `n` 日的工作日（自动不跨月，如 `0 10 15W * *`）
  - `dL`：每月最后一个星期 `d`（如 `0 17 ? * FRIL`）
  - `d#n`：每月第 `n` 个星期 `d`（如 `0 10 ? * MON#2`）
- 遵循标准 Vixie Cron 的 DOM/DOW 联合匹配语义

### 2. 公历时间与时区引擎 (`DateTime` / `TimeZone` / `ZonedDateTime`)
- 基于 Howard Hinnant 算法的 $O(1)$ 公历与 Unix 时间戳互转（`to_unix_seconds` / `from_unix_seconds`），精准处理闰年与 2 月 29 日
- 支持解析固定偏移及常见时区名（`Z`、`UTC`、`+08:00`、`UTC+5:30`、`CST`、`JST`、`EST`、`PST` 等）
- 支持跨时区调度与时刻换算（`next_in_tz` / `next_n_in_tz` / `prev_in_tz` / `with_tz`）

### 3. 范围查询、多任务调度器与冲突检测 (`Scheduler`)
- 双向触发预测：`matches`、`next` / `next_n`、`prev` / `prev_n`
- 区间与 SLA 估算：`between(start, end)`、`count_between`、`time_until_next`、`avg_interval_seconds`
- 多任务调度模拟：`Scheduler` 支持注册/启停/移除多任务、`next_due` 查询、`timeline` 合并时间线、以及 **`detect_conflicts` 同秒并发冲突检测**（帮助运维提前发现“惊群效应”与锁竞争）

### 4. 流式类型安全构建器 (`CronBuilder`)
- 链式 API 构造 Cron 表达式，避免手写字符串出错：
  `CronBuilder::new().at_time(23, 55).on_last_weekday_of_month().build()`

### 5. 中英文自然语言可读描述 (`describe_zh` / `describe_en`)
- 完整支持标准语法与 Quartz 扩展语法的中/英文自然语言翻译，便于管理后台与审计日志展示

### 6. 结构化错误诊断 (`CronError`)
- 精准区分 `EmptyExpression`、`InvalidFieldCount`、`InvalidFieldValue`、`OutOfRange`、`InvalidStep`、`InvalidRange`、`InvalidDateTime`、`InvalidTimeZone`、`DuplicateJob`

## 目录结构

```text
cronexpr/
├── moon.mod            # 模块元数据
├── moon.pkg            # 核心库包配置
├── error.mbt           # 结构化错误类型定义与格式化
├── datetime.mbt        # 公历 DateTime、闰年与星期计算
├── timezone.mbt        # Unix 时间戳、TimeZone 与 ZonedDateTime 跨时区调度
├── field.mbt           # 单字段解析、Quartz 特殊规则 (L/W/#) 与边界计算
├── cronexpr.mbt        # CronExpr 解析、匹配、next/prev 预测
├── schedule.mbt        # 区间查询、频率估算、多任务 Scheduler 与冲突检测
├── builder.mbt         # 流式 CronBuilder 构建器
├── describe.mbt        # 中英文人类可读描述生成器
├── cronexpr_test.mbt   # 黑盒单元测试
├── cronexpr_wbtest.mbt # 白盒单元测试
└── cmd/main/           # 7 大实用场景可运行演示程序
    ├── moon.pkg
    └── main.mbt
```

## 快速开始

### 运行测试

```bash
moon test
```

### 运行 7 大场景演示程序

```bash
moon run cmd/main
```

## 开源协议

本项目基于 [Apache-2.0](LICENSE) 协议开源。
