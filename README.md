# 微歇 FocusChime

一款极简、原生开发的 macOS「随机提示音」专注计时器，基于神经科学中的 **Gap Effect（清醒微歇 / 神经回放）** 与 **90/20 次昼夜节律** 理念打造。

## 界面预览

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/main-focus.png" alt="主计时界面" width="320" /><br />
      <sub><b>专注计时主界面</b>（隐藏随机响铃倒计时，支持暂停 / 结束与窗口置顶）</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/micro-break.png" alt="闭眼微歇与顶部轻浮窗" width="320" /><br />
      <sub><b>闭眼微歇 &amp; 顶部轻浮窗</b>（不抢输入焦点，听音自动恢复专注）</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/settings.png" alt="参数与轻柔提示音设置" width="340" /><br />
      <sub><b>设置面板</b>（时间节奏、一轮后是否续轮、4 套轻柔立体声提示音）</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/stats.png" alt="专注统计记录" width="340" /><br />
      <sub><b>专注统计记录</b>（今日/累计时长、近 7 天柱状趋势与历史明细）</sub>
    </td>
  </tr>
</table>

## 核心特性

- **随机间隔微歇**：专注期间按设定区间（默认 `3–5 分钟`）随机响起轻柔提示音，自动进入 `10 秒` 闭眼微歇，结束后轻音唤醒继续专注；不暴露下一次响铃倒计时，避免预期焦虑。
- **90 / 20 完整周期**：默认连续专注 `90 分钟` 后进入 `20 分钟` 大休息，可在设置中选择「一轮结束后自动开始下一轮」或「本轮结束后停止」。
- **四套真实采样轻柔乐器提示音**：基于 macOS 内置交响乐音色库（`AVAudioUnitSampler` + 音乐厅混响）实时渲染 4 种舒缓乐器和弦（**柔音电钢 / 治愈竖琴 / 清澈八音盒 / 轻柔吉他**），区分开始微歇、微歇结束与轮次完成，支持独立试听与音量调节；点击暂停或结束立即静音。
- **专注统计记录**：自动持久化记录今日专注时长、累计专注、完成轮数、近 7 天柱状趋势与历史明细（本地保存在 `~/Library/Application Support/FocusChime/stats.json`）。
- **轻量常驻体验**：顶部菜单栏实时显示状态，支持主窗口置顶，触发微歇时在屏幕顶部显示不抢输入焦点的轻浮窗倒计时。
- **零第三方依赖**：纯 Swift + SwiftUI + AVFoundation 编译，单条命令即可构建独立 `.app` 安装包。

## 环境要求

- macOS 14.0+（支持 Apple Silicon 与 Intel）
- Xcode Command Line Tools（`xcode-select --install`）

## 构建与安装

```bash
git clone https://github.com/supernc/focus-chime.git
cd focus-chime
chmod +x build.sh
./build.sh
```

脚本会自动生成应用图标、编译原生二进制、进行本地签名并安装到 `/Applications/FocusChime.app`。完成后可通过启动台或 Spotlight 搜索 **微歇** / `FocusChime` 启动。

## 目录结构

```text
.
├── Sources/
│   ├── AppMain.swift           # 应用入口、菜单栏常驻与单实例保护
│   ├── ContentView.swift       # 主计时界面与参数设置面板
│   ├── FloatingHUD.swift       # 微歇顶部不抢焦点浮窗
│   ├── FocusTimerManager.swift # 核心状态机、随机调度与计时统计
│   ├── Models.swift            # 阶段、音效主题、预设与本地设置持久化
│   ├── SoundEngine.swift       # 立体声轻柔提示音实时合成引擎
│   ├── StatsStore.swift        # 专注统计数据存储与汇总
│   └── StatsView.swift         # 专注统计与近 7 天趋势界面
├── docs/screenshots/           # 界面截图
├── generate_icon.swift         # 应用图标生成脚本
└── build.sh                    # 一键编译、签名与安装脚本
```
