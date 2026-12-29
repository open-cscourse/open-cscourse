#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#5C6B77")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FCEAEA")
#let soft-ink = rgb("#EEF2F5")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((3.10, 4.70), text(size: 7.8pt)[主机卸载的带宽落差])

  rect((0.3, 3.48), (5.9, 4.35), radius: 3pt, fill: soft-accent, stroke: 0.8pt + accent)
  content((3.10, 3.92), align(center, text(size: 7.0pt)[GPU HBM (80 GB, 3.35 TB/s)\ 半精度权重与前反向运算]))

  line((1.55, 3.48), (1.55, 2.48), mark: (end: ">", size: 0.12), stroke: 1.0pt + bad)
  line((2.25, 2.48), (2.25, 3.48), mark: (end: ">", size: 0.12), stroke: 1.0pt + bad)
  content((4.15, 2.98), align(center, text(size: 6.9pt, fill: bad)[PCIe 窄通道\ 32-64 GB/s]))

  rect((0.3, 1.58), (5.9, 2.48), radius: 3pt, fill: soft-ink, stroke: 0.7pt + ink)
  content((3.10, 2.03), align(center, text(size: 7.0pt)[主机 DRAM (数百 GB)\ 存主权重与矩，CPU 更新]))

  rect((0.3, 0.48), (5.9, 1.30), radius: 3pt, fill: soft-bad, stroke: 0.6pt + bad)
  content((3.10, 0.89), align(center, text(size: 6.8pt, fill: bad)[优化器步算术强度低且难重叠\ 仅作卡数受限时的保底方案]))

  content((11.45, 4.70), text(size: 7.8pt)[按作业完成时间排序的启用次序])

  let steps = (
    (3.75, soft-accent, accent, [1. 默认基线：BF16 混精 + FlashAttention]),
    (2.93, soft-ink, ink, [2. 压低激活：梯度累积调小微批 + 选择性重计算]),
    (2.11, soft-accent, accent, [3. 切常驻状态：优先 ZeRO-2，不足再升 FSDP / HSDP]),
    (1.29, soft-ink, ink, [4. 切单层激活：引入节点内张量并行与序列并行]),
    (0.47, soft-bad, bad, [5. 保底手段：全层重计算（+33% 算力）与主机卸载]),
  )
  for (idx, (yy, bg, st, lbl)) in steps.enumerate() {
    rect((6.7, yy), (16.0, yy + 0.58), radius: 3pt, fill: bg, stroke: 0.75pt + st)
    content((11.35, yy + 0.29), text(size: 7.0pt)[#lbl])
    if idx < 4 {
      line((11.35, yy), (11.35, yy - 0.24), mark: (end: ">", size: 0.10), stroke: 0.7pt + ink)
    }
  }
})
