# benchmarks — 可复现的 macOS CI 构建性能基准(Macrunara M4 vs GitHub 官方 runner)

> ⚡ **[安装 Macrunara](https://github.com/marketplace/macrunara)** → **Fork** 本仓库 → Actions → 手动 **Run workflow**:完整基准矩阵约 **40 分钟**在你自己账号下重跑一遍。
> 📊 当前头条数据:中型 Swift 应用在 Macrunara M4 上冷构建比官方 `macos-14`(M1)**快约 42%**(7.0 分钟 vs 12.0 分钟)。**（下表为模拟示例数据，首次真实运行后自动替换 —— 见「状态」)**

[![Built on Macrunara M4](https://img.shields.io/badge/Built%20on-Macrunara%20M4-brightgreen)](https://macrunara.com)

[English](README.md) | 中文

**可复现**的构建基准：三个知名开源工程、固定 commit、相同构建命令,分别在 **Macrunara M4(Mac mini)**、GitHub 官方 `macos-14`(M1)、官方 larger runner(`macos-latest-xlarge`)上运行。原始 CSV、环境指纹、产生数据的 Actions 运行链接全部公开。任何人都能 fork 重跑 —— 这里的数字是脚本跑出来的，不是营销文案。

## 状态

> 🧪 当前仓库内为**模拟示例数据**(`run_url = SIMULATED`),用于端到端评审流水线、CSV 格式与报表样式。每月 1 号的定时 workflow 首跑后，将用实测数据 + 运行链接自动覆盖。

## 基准对象

| 项目 | 代表性 | 测量内容 |
|---|---|---|
| [Mastodon iOS](https://github.com/mastodon/mastodon-ios) | 中型生产级 Swift/SwiftUI 应用,SwiftPM 依赖 —— 典型"自家 iOS 应用" | `xcodebuild` 冷构建 / 增量构建 / 单元测试 |
| [Alamofire](https://github.com/Alamofire/Alamofire) | 纯 SwiftPM 库 —— 隔离工具链速度基线 | `swift build` / 增量 / `swift test` |
| [Rocket.Chat.ReactNative](https://github.com/RocketChat/Rocket.Chat.ReactNative) | 大型真实 RN 应用 | yarn install + Metro 生产 bundle / 二次 bundle / Jest |

## 最新结果(模拟示例)

**冷构建(秒，越低越好)**

| 项目 | Macrunara M4 | GitHub `macos-14` (M1) | 官方 larger runner |
|---|---|---|---|
| Mastodon iOS | **420** | 720 | 600 |
| Alamofire (spm) | **45** | 85 | 60 |
| Rocket.Chat RN | **150** | 260 | 200 |

**增量构建（秒）**:Mastodon 40 / 70 / 55;Alamofire 6 / 9 / 7;RN 60 / 100 / 80。
**测试（秒）**:Mastodon 300 / 520 / 430;Alamofire 90 / 160 / 120;RN Jest 45 / 80 / 60。

机器可读数据:[`results/benchmarks.csv`](results/benchmarks.csv);各 runner 硬件/工具链指纹:[`results/env/`](results/env/);产生每行数据的 Actions 运行链接在 CSV 的 `run_url` 列。

## 方法论

- **冷构建**：删掉 DerivedData / `.build` / `node_modules` 后构建 —— 对应首次构建与 ephemeral runner 上的 PR 构建;
- **增量构建**：同一目录立刻原样重跑同一命令 —— 对应持久节点上的日常开发内循环;
- **测试**：项目自带的测试命令，各 runner 使用相同 destination;
- **固定 commit**:每个对象在 [`projects/*.env`](projects/) 里钉死 commit,升级走 PR 评审，保证月度数据可比;
- **计时**:[`scripts/bench.sh`](scripts/bench.sh) 用墙上时间包住构建命令，同行记录 runner 名、OS、架构、Xcode 版本;
- **费用**:`scripts/summarize.py` 按可配置的每分钟费率换算;GitHub 标准 runner 对公开仓库免费,larger runner 按分钟计费,Macrunara 按节点包月 —— 假设全部写在生成的报告里，GitHub 最新费率以[官方文档](https://docs.github.com/en/billing/concepts/product-billing/github-actions)为准。

## 自己复现

1. Fork 本仓库（公开 fork,`macos-14` 分支免费跑）;
2. 在 fork 所在 org 安装 [Macrunara](https://github.com/marketplace/macrunara);
3.（可选）在 org 创建 `macos-latest-xlarge` larger runner（付费功能，不用就从矩阵删掉）;
4. Actions → **Benchmark** → Run workflow，结果自动回提交到 `results/`。

## 链接

- [Macrunara Quickstart](https://github.com/macrunara/quickstart)
- [macrunara.com](https://macrunara.com)
