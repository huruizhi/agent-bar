# Agent Bar

[English](README.md) | **简体中文** | [繁體中文](README.zh-TW.md)

<p align="center">
  <img src="./assets/readme/hero.zh-CN.svg" width="100%"
       alt="Agent Bar v1.0.0 四幕动态演示：展示在 macOS 屏幕顶端悬停速览、展开双栏梳状额度看板、弹出七日 Token 周报卡与任务完成提醒">
</p>

Agent Bar 将 **Antigravity**、**Codex** 与 **Claude Code** 的实时任务状态、限额进度以及最近 7 天的 Token 费用周报固定在 Mac 屏幕最顶端。基于原生 Swift 与 AppKit 构建，无需后台服务器或配置 API Key，所有会话状态、额度快照与统计缓存均保存在本机用户目录下。

**版本 1.2.1** · macOS 14+ · 双架构原生（`arm64` & `x86_64`） · [Releases 下载](https://github.com/huruizhi/agent-bar/releases) · [变更记录](CHANGELOG.md) · [MIT 许可](LICENSE)

## 界面与核心呈现

- **顶端收合窄条：** 紧贴屏幕最上沿（或 MacBook 刘海），同时展示最多两个已连接工具。任务执行时图标平滑旋转，结束后顺向减速回正至 `0°` 竖直角度；后台任务完成未读时亮起绿点提醒，底边细光条提示未读完成或限额异常。
- **鼠标悬停摘要：** 指针停在窄条上时以弹簧动画向两侧伸展，显示当前额度百分比与重置倒计时（Antigravity 在窄条固定展示 Gemini 模型额度）。
- **双栏额度看板：** 点击窄条展开水平对齐的并排梳状刻度条、订阅等级徽章（`PRO`、`MAX`、`ULTRA`）、重置时间、同步状态及「**周报**」入口。
- **七日 Token 周报：** 汇总最近 7 天本机日志的总 Token 消耗、折合公开 API 美元费用、双工具占比条、每日柱状图、剥离思考档位后缀并合并计数的 Top 3 基础模型与累计段位，支持一键拷贝或导出 `2x` 高清 PNG（`720×940`）。

开发版（`AgentBar --weekly-report-dump`）本机实测输出样本：

```json
{
  "pair": ["antigravity", "codex"],
  "weekly_tokens": 1462328992,
  "estimated_usd": 235.05,
  "lifetime_tokens": 2497005810,
  "models": [
    { "model": "gpt-6.2-sol", "provider": "codex", "tokens": 1399212733, "estimated_usd": 212.67 },
    { "model": "gpt-6.1-sol", "provider": "codex", "tokens": 40172929, "estimated_usd": 7.94 },
    { "model": "gemini-4-carbon", "provider": "antigravity", "tokens": 16651089, "estimated_usd": 10.89 }
  ]
}
```

## 工作机制

<p align="center">
  <img src="./assets/readme/architecture.svg" width="100%"
       alt="数据流架构图：Antigravity、Codex 与 Claude Code 本机文件经由 ~/.claude/tools/island/ 缓存交由 Agent Bar.app 渲染">
</p>

Agent Bar 通过三条纯本机路径采集状态与用量，不拦截网络流量：

| 工具 | 任务状态来源 | 额度与 Token 统计来源 | 连接方式 |
| --- | --- | --- | --- |
| **Antigravity** | `~/.gemini/config/hooks.json` 官方生命周期 hook | 额度优先从正在运行的桌面版读取，读不到时使用已登录的 `agy` CLI。Token 用量来自 `~/.gemini/antigravity*/brain/**/transcript.jsonl`。 | 在设置页点击「连接」 |
| **Codex** | 只读监听 `~/.codex/sessions/**/*.jsonl` | 会话日志内官方 `rate_limits` 百分比与 `token_count` 增量 | 检测到目录自动启用 |
| **Claude Code** | `~/.claude/settings.json` 生命周期 hook | `~/.claude/projects/**/*.jsonl` 会话记录本机估算与明细 | 在设置页点击「连接」 |

额度快照持久化于 `~/.claude/tools/island/quota-cache.json`，展开看板时直接秒读缓存渲染，不阻塞等待 CLI；后台每 15 分钟静默同步一次（任一窗口跨过重置时间点时自动提前刷新）。周报统计按文件修改时间与字节大小增量缓存于 `weekly-report-cache.json`。

## 安装与首次配置

### 方式一：直接下载安装包

1. 从 [GitHub Releases](https://github.com/huruizhi/agent-bar/releases/latest) 下载 [`Agent-Bar-1.2.1.zip`](https://github.com/huruizhi/agent-bar/releases/download/v1.2.1/Agent-Bar-1.2.1.zip)，解压后将 **Agent Bar.app** 拖入 `/Applications`。
2. 应用采用本地自签名（未绑定付费 Apple Developer ID 证书），首次启动前清除一次隔离属性即可正常打开：

```sh
xattr -cr "/Applications/Agent Bar.app"
open -a "/Applications/Agent Bar.app"
```

### 方式二：从源码编译安装

需安装 Xcode 或命令行开发工具（提供 `swiftc` 与 `/usr/bin/python3`）：

```sh
git clone https://github.com/huruizhi/agent-bar.git
cd agent-bar
./build.sh
```

### 首次使用步骤

1. **连接工具：** 在屏幕顶端小岛按右键 →「**设置…**」（`⌘,`）→「**工具与额度**」，在 **Antigravity** 或 **Claude Code** 下点击「连接」（写入前会自动备份原配置文件）；**Codex** 会自动识别本机日志。
2. **开启最多两个工具：** 打开最多两个已连接工具的显示开关；未连接的工具与第三个工具会自动置灰禁用。
3. **调整水平位置：** 按住顶端小岛左右拖动即可避开系统菜单栏图标；在小岛按右键选择「**居中**」（或前往「设置 → 一般 → 居中」）可一键恢复居中。

## 交互控制

| 操作 | 行为 |
| --- | --- |
| **左键点击小岛** | 展开／收合额度看板（点击外部区域自动收合） |
| **按住顶部左右拖动** | 沿屏幕最顶端水平移动并持久化保存偏移量 |
| **双指左右滑动** | 在执行中的任务卡片与额度看板之间切换 |
| **右键点击小岛** | 弹出管理菜单（居中、收起当前任务、周报、设置、关于、结束） |
| **点击右下角同步时间** | 立即触发一次后台额度刷新 |

## 兼容性与已知限制

- **系统要求：** macOS 14 Sonoma 及以上（原生支持 Apple Silicon `arm64` 与 Intel `x86_64`）；Hook 脚本使用系统内置 `/usr/bin/python3`。
- **双工具并排上限：** 收合窄条、额度看板与周报对比条最多同时展示两个已连接工具。
- **额度精度差异：** Codex 与 Antigravity 读取官方本机输出中的账户级百分比与重置时间；Claude Code 因本机日志不含官方剩余额度百分比，看板刻度条为本机加权预算估算，而周报则精确统计逐字稿中的实际 Token 明细。
- **API 费用估算：** 周报美元金额按各模型公开标准 API 单价（Input / Output / Cache Write / Cache Read）折算供横向参考，不含订阅月费与长上下文加价。

## 仓库结构

```text
.
├── Sources/              # Swift & SwiftUI 主程序、额度监控、设置面板与周报统计
├── hook/                 # 随应用打包的 Claude Code / Antigravity / 通知 Python 脚本
├── app/                  # Info.plist 与多分辨率 AppIcon.icns
├── scripts/bundle.sh     # 单架构开发版与双架构正式版 .app 打包脚本
├── build.sh              # 本地编译、签名校验与 /Applications 原子替换安装
└── release.sh            # 版本号更新、双架构打包压缩、Git 打标与 GitHub Release 发布
```

## 卸载方式

1. 打开「设置 → 工具与额度」，对已连接的 Antigravity 与 Claude Code 点击「**断开连接**」移除 hook。
2. 打开「设置 → 一般」关闭「登录时自动启动」，随后在小岛按右键选择「**结束 Agent Bar**」。
3. 将 `/Applications/Agent Bar.app` 移至废纸篓；如需彻底清理缓存可一并删除 `~/.claude/tools/island/`。

## 许可协议

基于 [MIT License](LICENSE) 发布。第三方音效许可声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
