# inspect-ledger 设备巡检台账 CLI

面向设备维修与巡检人员的命令行台账工具，使用 [MoonBit](https://www.moonbitlang.com/) 开发，本地 JSON 文件存储，无需数据库、离线可用。

MoonBit 线上开源黑客松参赛项目。需求来自地铁通号设备维修的真实场景：设备台账靠纸质记录和 Excel 分散维护，巡检到期易遗漏、故障进度难追踪、统计导出耗时。

## 功能

- **设备登记/查询**：编号、名称、位置、巡检周期；按关键词（编号/名称/位置）查询；重复编号拒绝
- **巡检记录**：设备、日期、巡检项目、结果、巡检人；校验设备存在与日期合法
- **到期提醒**：按上次巡检日期 + 周期计算下次到期日，列出逾期与临期设备；从未巡检的设备立即提醒
- **故障台账**：故障登记、按状态查询、关闭并记录关闭日期
- **查询统计**：设备总数、巡检记录数、异常巡检数、故障未关闭/已关闭数
- **CSV/JSON 导出**：设备/巡检/故障三张表导出 CSV（带表头与字段转义），或整库导出 JSON
- **本地 JSON 存储**：默认 `ledger.json`，`--db` 指定台账文件

## 安装

安装 MoonBit 工具链（Linux/macOS）：

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
export PATH="$HOME/.moon/bin:$PATH"
moon version --all
```

国内网络可使用镜像：`https://cli.moonbitlang.cn/install/unix.sh`。

Windows（PowerShell）：

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser; irm https://cli.moonbitlang.com/install/powershell.ps1 | iex
```

## 运行

```bash
git clone https://github.com/1s5w/inspect-ledger.git
cd inspect-ledger

# 写入示例数据（地铁通号设备：转辙机、计轴、UPS、联锁机柜）
moon run cmd/main --target native -- seed

# 查询设备 / 到期提醒 / 统计
moon run cmd/main --target native -- list-devices
moon run cmd/main --target native -- due 2026-12-24 7
moon run cmd/main --target native -- stats
```

构建原生二进制：

```bash
moon build --target native
# 产物：_build/native/debug/build/cmd/main/main.exe
```

## 命令一览

```
inspect-ledger [--db 台账文件] <命令> [参数]

seed                                  写入示例数据
add-device 编号 名称 位置 周期天数    登记设备
list-devices [关键词]                 查询设备
inspect 设备编号 日期 项目 结果 巡检人  录入巡检记录
list-inspections [设备编号]           查询巡检记录
due 日期 [天数]                       到期提醒（默认7天内）
add-fault 编号 设备编号 日期 描述     登记故障
list-faults [状态]                    查询故障台账
close-fault 编号 日期                 关闭故障
stats                                 统计汇总
export-csv devices|inspections|faults 导出CSV到标准输出
export-json                           导出JSON到标准输出
```

日期格式统一为 `YYYY-MM-DD`。示例：

```bash
moon run cmd/main --target native -- add-device TX-01 专用通信终端 设备机房 60
moon run cmd/main --target native -- inspect TX-01 2026-12-24 状态巡视 正常 王工
moon run cmd/main --target native -- add-fault F-002 TX-01 2026-12-24 通信告警
moon run cmd/main --target native -- close-fault F-002 2026-12-25
moon run cmd/main --target native -- export-csv devices > devices.csv
```

## 示例数据

`examples/sample-ledger.json` 为示例台账，可直接使用：

```bash
moon run cmd/main --target native -- --db examples/sample-ledger.json due 2026-12-24 7
```

## 项目结构

```
inspect-ledger/
├── moon.mod                  # 模块配置（preferred_target = native）
├── moon.pkg                  # 库包配置
├── ledger.mbt                # 核心逻辑：数据模型、台账操作、日期计算、到期提醒、统计、CSV/JSON
├── ledger_wbtest.mbt         # 单元测试（9 个）
├── cmd/main/
│   ├── moon.pkg              # 可执行包配置
│   └── main.mbt              # CLI 入口：参数解析、文件 IO、命令分发
└── examples/
    └── sample-ledger.json    # 示例台账数据
```

设计：核心逻辑为纯函数（台账进、台账出），文件 IO 只在 `cmd/main` 中通过 `moonbitlang/core/async/fs` 完成，便于单元测试。日期计算使用 days-from-civil 算法，不依赖系统时间，`due` 命令以传入日期为准，结果可复现。

## 测试

```bash
moon check --target native
moon test --target native
```

测试覆盖：日期解析/格式化往返与非法日期拒绝、设备登记与重复编号拒绝、关键词查询、巡检录入校验、到期提醒（逾期/临期/从未巡检）、故障登记与关闭、统计汇总、JSON 往返、CSV 表头与字段转义。

## 许可证

Apache-2.0
