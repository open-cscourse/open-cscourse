#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let muted = rgb("#60707E")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 上层：PassManager 驱动的转换遍流水线
  rect((0.2, 3.55), (16.6, 5.95), radius: 4pt, stroke: 0.8pt + ink, fill: rgb("#FAFCFD"))
  content((0.55, 5.58), anchor: "west", text(weight: "bold", fill: ink)[PassManager 优化流水线 (按序调度转换遍)])

  rect((0.6, 4.00), (4.8, 5.15), radius: 3pt, stroke: 0.8pt + accent, fill: soft)
  content((2.7, 4.76), text(weight: "bold", fill: accent)[转换遍 1: mem2reg])
  content((2.7, 4.30), text(size: 7.4pt, fill: ink)[栈槽提升 + 插入 φ])

  rect((6.3, 4.00), (10.5, 5.15), radius: 3pt, stroke: 0.8pt + accent, fill: soft)
  content((8.4, 4.76), text(weight: "bold", fill: accent)[转换遍 2: ConstProp])
  content((8.4, 4.30), text(size: 7.4pt, fill: ink)[常量折叠与操作数替换])

  rect((12.0, 4.00), (16.2, 5.15), radius: 3pt, stroke: 0.8pt + accent, fill: soft)
  content((14.1, 4.76), text(weight: "bold", fill: accent)[转换遍 3: DCE])
  content((14.1, 4.30), text(size: 7.4pt, fill: ink)[零引用指令连锁剔除])

  line((4.8, 4.58), (6.3, 4.58), stroke: 0.85pt + ink, mark: (end: ">", size: 0.15))
  line((10.5, 4.58), (12.0, 4.58), stroke: 0.85pt + ink, mark: (end: ">", size: 0.15))

  // 下层：AnalysisManager 缓存与失效控制（标题置于底部，避免与跨层箭头交叉）
  rect((0.2, 0.15), (16.6, 2.65), radius: 4pt, stroke: 0.8pt + accent, fill: rgb("#FAFEFF"))
  content((8.4, 0.45), text(weight: "bold", fill: accent)[AnalysisManager 分析结果缓存池 (按需计算与定向失效)])

  rect((1.0, 0.90), (7.6, 2.20), radius: 3pt, stroke: 0.75pt + accent, fill: white)
  content((4.3, 1.80), text(weight: "bold", fill: accent)[分析遍: DominatorTree (支配树)])
  content((4.3, 1.25), text(size: 7.4pt, fill: muted)[CFG 拓扑未变 → 全程保留缓存复用])

  rect((9.2, 0.90), (15.8, 2.20), radius: 3pt, stroke: 0.75pt + bad, fill: rgb("#FFF5F5"))
  content((12.5, 1.80), text(weight: "bold", fill: bad)[分析遍: DefUseChain (定义使用链)])
  content((12.5, 1.25), text(size: 7.4pt, fill: bad)[操作数被改写 → invalidate 触发按需重算])

  // 上下交互箭头
  line((2.7, 2.20), (2.7, 4.00), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  content((1.85, 3.12), text(size: 7.2pt, fill: accent)[查询 DF])

  line((7.9, 4.00), (6.1, 2.20), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  content((5.95, 3.12), text(size: 7.2pt, fill: accent)[保留 idom])

  line((8.9, 4.00), (10.9, 2.20), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: (end: ">", size: 0.14))
  content((10.85, 3.12), text(size: 7.2pt, fill: bad)[声明失效])

  line((14.1, 2.20), (14.1, 4.00), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  content((15.05, 3.12), text(size: 7.2pt, fill: accent)[重算引用数])
})
