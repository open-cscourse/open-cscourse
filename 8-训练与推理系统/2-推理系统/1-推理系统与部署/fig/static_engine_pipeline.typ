#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F7")
#let muted = rgb("#64748B")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Phase 1: Offline Compilation
  rect((0.0, 3.15), (17.2, 6.05), radius: 4pt, fill: rgb("#F8FAFC"), stroke: 0.8pt + rgb("#CBD5E1"))
  content((0.4, 5.62), anchor: "west", text(weight: "bold", fill: accent)[离线构建期 (Builder，一次性耗时数分钟，摊薄至亿次调用)])

  let steps = (
    ("ONNX 中间图", "剥离 Python 依赖"),
    ("常量折叠与融合", "Conv+BN+ReLU 合一"),
    ("INT8 校准调优", "KL 散度 + 核搜索"),
    ("静态内存池规划", "生命周期区间着色"),
  )
  for i in range(0, 4) {
    let x0 = 0.45 + i * 4.15
    rect((x0, 3.52), (x0 + 3.65, 5.18), radius: 3pt, fill: white, stroke: 0.8pt + accent)
    content((x0 + 1.82, 4.64), text(size: 8pt, weight: "bold", steps.at(i).at(0)))
    content((x0 + 1.82, 4.02), text(size: 7.4pt, fill: muted, steps.at(i).at(1)))
    if i < 3 {
      line((x0 + 3.65, 4.35), (x0 + 4.15, 4.35), stroke: 0.8pt + accent, mark: (end: ">"))
    }
  }

  // Serialized plan arrow down
  line((14.9, 3.52), (14.9, 2.7), stroke: 1.0pt + accent, mark: (end: ">"))
  content((15.1, 2.98), anchor: "west", text(size: 7.4pt, weight: "bold", fill: accent)[.plan 引擎文件])

  // Phase 2: Online Runtime
  rect((0.0, 0.0), (17.2, 2.7), radius: 4pt, fill: soft, stroke: 0.8pt + accent)
  content((0.4, 2.28), anchor: "west", text(weight: "bold", fill: ink)[在线运行期 (IExecutionContext，零动态分配，毫秒级确定性执行)])

  rect((0.45, 0.35), (5.5, 1.85), radius: 3pt, fill: white, stroke: 0.7pt + ink)
  content((2.97, 1.38), text(size: 8pt, weight: "bold")[多 CUDA 流异步重叠])
  content((2.97, 0.8), text(size: 7.4pt, fill: muted)[H2D 拷贝 || 融合核执行 || D2H])

  line((5.5, 1.1), (6.2, 1.1), stroke: 0.8pt + ink, mark: (end: ">"))

  rect((6.2, 0.35), (12.1, 1.85), radius: 3pt, fill: white, stroke: 0.7pt + accent)
  content((9.15, 1.42), text(size: 8pt, weight: "bold", fill: accent)[O(1) 乒乓静态工作区复用])
  rect((6.6, 0.52), (9.0, 1.05), radius: 2pt, fill: soft, stroke: 0.6pt + accent)
  content((7.8, 0.78), text(size: 7.3pt)[Buffer A (奇层)])
  rect((9.3, 0.52), (11.7, 1.05), radius: 2pt, fill: rgb("#FEF3C7"), stroke: 0.6pt + rgb("#D97706"))
  content((10.5, 0.78), text(size: 7.3pt)[Buffer B (偶层)])

  line((12.1, 1.1), (12.8, 1.1), stroke: 0.8pt + ink, mark: (end: ">"))

  rect((12.8, 0.35), (16.75, 1.85), radius: 3pt, fill: white, stroke: 0.7pt + ink)
  content((14.77, 1.38), text(size: 8pt, weight: "bold")[子图执行提供者])
  content((14.77, 0.8), text(size: 7.4pt, fill: bad)[避免碎切回退 CPU 拷贝])
})
