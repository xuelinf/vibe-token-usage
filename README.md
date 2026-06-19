# AI航行日记

AI航行日记是一个 macOS 菜单栏小工具，用来自动读取本机 Codex CLI 与 Claude Code 的使用记录，并展示今日 token 消耗、账号额度、使用时段和近期使用热力图。

项目当前是自用验证版，包含一个 SwiftUI 菜单栏 App、一个本地用量 collector，以及用于早期设计验证的 Vite 原型。

## 功能

- 菜单栏常驻，点击后显示紧凑弹窗。
- 展示今日 token 总消耗，并按 GPT/Codex 与 Claude Code 拆分。
- 展示 Codex 与 Claude Code 的额度剩余情况。
- 展示当天 24 小时使用分布，方便看出自己通常在什么时段使用 AI。
- 展示近期使用热力图，按主导平台使用 GPT 蓝或 Claude 橘，并按总量调整深浅。
- 支持一键刷新和 10 分钟自动刷新。
- 支持打包为拖拽安装式 DMG。

## 数据来源

collector 只读取本机已有日志，不上传数据：

- Codex token：`~/.codex/sessions/**/*.jsonl`
- Codex quota：优先读取 `~/.codex/logs_2.sqlite` 中的 `codex.rate_limits` websocket 事件，失败时回退 session JSONL 中的 rate limit 信息
- Claude Code token：`~/.claude/projects/**/*.jsonl`
- Claude quota：可选调用 `claude --print /usage --output-format json`

所有 day/hour/today 统计都按 `Asia/Shanghai` 聚合。小时柱状图只展示当天上海日期的数据，不混入历史同小时数据。

## 目录结构

```text
.
├── vibe-radar-mac/          # SwiftUI macOS MenuBarExtra app
│   ├── Sources/
│   ├── Resources/
│   └── scripts/
└── vibe-radar-prototype/    # Vite prototype + Node.js collector
    ├── collector/
    ├── scripts/
    └── src/
```

## 环境要求

- macOS 13+
- Xcode Command Line Tools / Swift 6 toolchain
- Node.js 18+
- 如果要读取 Claude quota，需要本机已安装并登录 Claude Code CLI
- 如果要读取真实 Codex 数据，需要本机已有 Codex CLI 使用日志

## 安装依赖

```bash
cd vibe-radar-prototype
npm install
```

SwiftPM 依赖由 Swift 自动处理，目前没有第三方 Swift package。

## 运行 collector

```bash
cd vibe-radar-prototype
npm run collector -- --pretty
```

可选参数：

```bash
npm run collector -- --pretty --no-claude-quota
npm run collector -- --claude-root /path/to/claude/projects --codex-root /path/to/codex/sessions
```

## 运行原型

```bash
cd vibe-radar-prototype
npm run dev
```

## 运行 macOS App

```bash
cd vibe-radar-mac
swift run VibeRadar
```

也可以先构建 app bundle：

```bash
cd vibe-radar-mac
./scripts/build_app.sh
```

输出位置：

```text
vibe-radar-mac/build/AI航行日记.app
```

## 打包 DMG

```bash
cd vibe-radar-mac
./scripts/build_dmg.sh
```

输出位置：

```text
vibe-radar-mac/dist/AI航行日记-0.1.0.dmg
```

打包脚本会：

- 构建 release app bundle
- 复制 collector 脚本进 app resources
- ad-hoc codesign
- 生成带背景图、Applications 快捷方式和自定义图标的 DMG
- 写入 `.sha256`

## 测试

collector 测试：

```bash
cd vibe-radar-prototype
npm run test:collector
```

Swift 核心检查：

```bash
cd vibe-radar-mac
swift run VibeRadarCoreChecks
```

DMG 校验：

```bash
cd vibe-radar-mac
hdiutil verify "dist/AI航行日记-0.1.0.dmg"
codesign --verify --deep --strict --verbose=2 "build/AI航行日记.app"
```

## 隐私说明

这个项目默认只在本机读取本地日志并在本机展示统计结果。当前代码没有网络上传逻辑。需要注意的是，collector 会读取本机 Codex 与 Claude Code 的本地使用记录，因此如果未来加入同步、云备份或分享功能，应先做明确的数据脱敏与用户授权设计。

## 当前状态

这是个人自用验证版，还没有做完整产品化处理。后续可能补充：

- 开机启动
- 更完整的错误态与空态
- GLM / MiMo 等更多模型来源
- 更稳定的发行签名与 notarization
- 更完善的设置页

