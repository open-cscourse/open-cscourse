#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let accent_bg = rgb("#E6F4F7")
#let ink = rgb("#1F2D3A")
#let muted = rgb("#5C6F82")
#let bad = rgb("#C92A2A")
#let bad_bg = rgb("#FDECEC")
#let neutral_bg = rgb("#F4F6F8")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 上半部：三阶段异构闭环
  content((8.2, 8.1), text(weight: "bold", size: 9pt)[单步异构三阶段闭环与 72B 模型静态显存账本])

  rect((0.0, 5.6), (4.6, 7.3), radius: 4pt, fill: bad_bg, stroke: 1pt + bad)
  content((2.3, 6.75), text(weight: "bold", fill: bad)[1. 自回归采样 Rollout])
  content((2.3, 6.05), text(size: 7.8pt)[访存受限，耗时占 63%–87%])

  rect((5.8, 5.6), (10.4, 7.3), radius: 4pt, fill: neutral_bg, stroke: 1pt + muted)
  content((8.1, 6.75), text(weight: "bold")[2. 验证沙箱与打分])
  content((8.1, 6.05), text(size: 7.8pt)[单测规则或奖励模型判分])

  rect((11.6, 5.6), (16.4, 7.3), radius: 4pt, fill: accent_bg, stroke: 1pt + accent)
  content((14.0, 6.75), text(weight: "bold", fill: accent)[3. 策略更新 Trainer])
  content((14.0, 6.05), text(size: 7.8pt)[算力受限，稠密矩阵前反向])

  line((4.6, 6.45), (5.8, 6.45), mark: (end: ">"), stroke: 1pt + ink)
  line((10.4, 6.45), (11.6, 6.45), mark: (end: ">"), stroke: 1pt + ink)

  // 底部回传新权重闭环箭头
  line((14.0, 5.6), (14.0, 4.7), (2.3, 4.7), (2.3, 5.6), mark: (end: ">"), stroke: (paint: accent, thickness: 1pt, dash: "dashed"))
  rect((5.9, 4.35), (10.5, 5.05), radius: 3pt, fill: white, stroke: 0.7pt + accent)
  content((8.2, 4.7), text(size: 7.8pt, fill: accent)[流式权重重同步 (新参数广播)])

  // 下半部：PPO vs GRPO 72B 显存条形对比
  content((1.4, 3.1), text(weight: "bold")[PPO (2734 GiB)])
  rect((3.2, 2.65), (8.2, 3.55), fill: accent_bg, stroke: 0.9pt + accent)
  content((5.7, 3.1), text(size: 7.8pt)[Actor 训练态 1073G])
  rect((8.2, 2.65), (13.2, 3.55), fill: bad_bg, stroke: 0.9pt + bad)
  content((10.7, 3.1), text(size: 7.8pt, fill: bad)[Critic 训练态 1073G])
  rect((13.2, 2.65), (16.4, 3.55), fill: neutral_bg, stroke: 0.9pt + muted)
  content((14.8, 3.1), text(size: 7.5pt)[Ref+KV 588G])

  content((1.4, 1.4), text(weight: "bold", fill: accent)[GRPO (1661 GiB)])
  rect((3.2, 0.95), (8.2, 1.85), fill: accent_bg, stroke: 0.9pt + accent)
  content((5.7, 1.4), text(size: 7.8pt)[Actor 训练态 1073G])
  rect((8.2, 0.95), (11.4, 1.85), fill: neutral_bg, stroke: 0.9pt + muted)
  content((9.8, 1.4), text(size: 7.5pt)[Ref+KV 588G])
  rect((11.6, 0.95), (16.4, 1.85), radius: 3pt, fill: white, stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  content((14.0, 1.4), text(size: 7.6pt, fill: accent)[组内均值替代 Critic (省 39%)])
})
