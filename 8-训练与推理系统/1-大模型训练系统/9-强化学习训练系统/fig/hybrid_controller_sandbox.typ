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

  // 顶层：单控制器驱动进程
  rect((1.6, 5.4), (14.8, 6.8), radius: 4pt, fill: accent_bg, stroke: 1pt + accent)
  content((8.2, 6.32), text(weight: "bold", fill: accent)[单控制器驱动进程 (Single-Controller 控制流 DAG)])
  content((8.2, 5.75), text(size: 7.6pt)[十余行代码编排 PPO / GRPO，进程间仅传递轻量异步 Future 句柄])

  // 中下层左：采样 SPMD 组
  rect((0.2, 2.2), (5.2, 4.1), radius: 4pt, fill: neutral_bg, stroke: 0.9pt + ink)
  content((2.7, 3.5), text(weight: "bold")[多控制器采样组])
  content((2.7, 2.75), text(size: 7.6pt)[SPMD 推理引擎 (vLLM / SGLang)])

  // 中下层中：训练 SPMD 组
  rect((5.8, 2.2), (10.8, 4.1), radius: 4pt, fill: neutral_bg, stroke: 0.9pt + ink)
  content((8.3, 3.5), text(weight: "bold")[多控制器训练组])
  content((8.3, 2.75), text(size: 7.6pt)[SPMD 训练器 (Megatron / FSDP)])

  // 中下层右：高并发沙箱服务池
  rect((11.4, 2.2), (16.4, 4.1), radius: 4pt, fill: bad_bg, stroke: 0.9pt + bad)
  content((13.9, 3.5), text(weight: "bold", fill: bad)[高并发验证沙箱池])
  content((13.9, 2.75), text(size: 7.6pt)[98% 时间等模型，内存超额分配])

  // 底部说明条：传输协议与安全隔离
  rect((0.2, 0.5), (10.8, 1.45), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((5.5, 0.98), text(size: 7.6pt, fill: accent)[传输协议 (collect / dispatch)：跨异构并行工作进程直传张量])

  rect((11.4, 0.5), (16.4, 1.45), radius: 3pt, fill: white, stroke: 0.8pt + bad)
  content((13.9, 0.98), text(size: 7.5pt, fill: bad)[seccomp + 禁网 + 配额防篡改])

  // 控制流虚线
  line((4.2, 5.4), (2.7, 4.1), mark: (end: ">"), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  line((8.2, 5.4), (8.3, 4.1), mark: (end: ">"), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  line((12.2, 5.4), (13.9, 4.1), mark: (end: ">"), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))

  // 数据流实线
  line((5.2, 3.15), (5.8, 3.15), mark: (start: "<", end: ">"), stroke: 1.1pt + accent)
  line((5.2, 3.7), (11.4, 3.7), mark: (start: "<", end: ">"), stroke: 0.9pt + bad)
  line((5.5, 1.45), (5.5, 3.1), stroke: (paint: accent, thickness: 0.7pt, dash: "dotted"))
  line((13.9, 1.45), (13.9, 2.2), stroke: (paint: bad, thickness: 0.7pt, dash: "dotted"))
})
