<div align="center">

# LiquidLensDemo

用 UIKit 私有 `_UILiquidLensView` 复刻**新版 ChatGPT iOS App 的底部 tab bar**：
一枚悬浮的液态玻璃「透镜」作为选中块，图标只有在被镜片覆盖时才着色。

[English](README.md) · **简体中文**

<a href="docs/liquid-lens-demo.mp4">
  <img src="docs/liquid-lens-demo.gif" width="300" alt="Liquid Lens tab bar demo">
</a>

<sub>点击画面播放完整视频 —— `docs/liquid-lens-demo.mp4`，60 fps</sub>

![platform](https://img.shields.io/badge/iOS-26.0%2B-blue)
![uikit](https://img.shields.io/badge/UIKit-private_API-orange)
![license](https://img.shields.io/badge/license-MIT-green)

</div>

> [!WARNING]
> **本项目使用了 Apple 私有 API。**
> `_UILiquidLensView`、`_UITabSelectionView` 以及这里用到的方法
> （`initWithRestingBackground:`、`setStyle:`、`setLiftedContentMode:`、`setWarpsContentBelow:`、
> `setLifted:animated:alongsideAnimations:completion:`、`setLiftedContentView:`、
> `updateGlassPlacementIfNeededWithAnimated:` 等）都没有公开文档、不在任何兼容性承诺之内，
> 可能在任意一次 iOS 更新中改名、改签名或直接消失，App Store 审核也大概率不会通过。
> 这段代码**不能直接用于要上架的产品**。如需用于实际项目请自行处理：自研等效渲染、
> 运行时能力探测、灰度降级、法务与审核风险评估等，由此产生的一切后果由使用者自行承担。

## 复刻目标

新版 ChatGPT 的底部 tab bar 没有外圈 track，选中态是一枚独立的玻璃胶囊。

<a href="docs/lens-before.mp4">
  <img src="docs/lens-before.gif" width="640" alt="本仓库早期版本的透镜效果">
</a>

上面这段是**本仓库早期版本**的「改造前」记录：镜片被拉成一条过宽的扁胶囊，图标在玻璃边缘
被重复、拖影，单击一个 item 时观感完全不像系统 bar。现在的实现按真实 `UITabBar` 的节奏和几何
重做了位移与收放（见顶部视频）。

## 实现要点

- **透镜本体**：直接把 `_UILiquidLensView` 挂在 bar 里，配置与系统浮动胶囊一致
  （`style = 1`、`liftedContentMode = 1`、`warpsContentBelow = true`）。
- **静止底色**：浅色用 `_UITabSelectionView`（和系统同一套材质）；深色用提亮的半透明白，
  因为系统填充在近黑卡片上几乎不可见。
- **着色范围**：底层是一份完整着色的彩虹图标，只通过镜片这个 portal 显示；上层是灰色图标，
  并按镜片形状挖空。于是**只有被镜片覆盖的位置才着色**，与标准 `UITabBar` 的行为一致。
- **点击位移**：逐帧分析真实 `UITabBar` 后，用采样关键帧近似——总时长约 0.3 s，
  每跨一格脉冲一次，宽度最多增加一格，跨三格也不会再拉成整条 bar 宽。
- **拖动**：横向拖动可连续 scrub，松手后吸附到最近的 item。

## 运行

工程由 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 生成，`project.yml` 是唯一事实来源：

```bash
xcodegen generate
open LiquidLensDemo.xcodeproj
```

需要 Xcode 27 与 iOS 26 及以上的模拟器或真机。低于 iOS 26 时私有类不存在，
不会绘制选中块（只保留静态图标），请自行实现降级方案。

录制演示视频用的自动轮播开关（可选）：

```bash
xcrun simctl launch booted com.jyuuroku.liquidlensdemo.LiquidLensDemo -LensAutoPlay YES
```

## 目录结构

```
LiquidLensDemo/
├── LensBar.swift          # 透镜 bar 本体，所有私有 API 调用都集中在这里
├── SystemTabCard.swift    # 对照组：真实 UITabBarController
├── ViewController.swift   # 演示页面与卡片布局
└── AppDelegate.swift
docs/                      # README 用到的演示视频与 GIF 预览
project.yml                # XcodeGen 配置
```

## 免责声明

- 本项目是个人技术研究与演示，与 OpenAI、Apple 均无关联，也未获其授权或认可。
  「ChatGPT」是 OpenAI 的商标，「iOS」「UIKit」「Liquid Glass」是 Apple 的商标，
  此处仅用于说明复刻对象。
- 使用私有 API 可能违反 App Store 审核指南，也可能因系统更新导致崩溃或界面异常。
  作者不对任何直接或间接损失负责，请自行评估风险。
- 代码按「现状」提供，不附带任何明示或暗示的担保，包括但不限于适销性与特定用途适用性。
- 演示中的图标来自 SF Symbols，仅用于示例。

## License

[MIT](LICENSE) © 2026 Jyuuroku
