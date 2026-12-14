// 第 5 步：同一个扫描在 GPU 的三层上各用一种实现。本机没有 GPU，图中不含任何实测数字，
// 结构依据斯坦福 CS149 第 8 讲与飞智开源课程《Reduce、Scan 和 Sort 算子的 Triton 实现》。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let lane = 0.3
  // 第一层：线程束内
  rect((0.3, 2.9), (4.3, 4.25), stroke: 0.8pt + ink, fill: luma(248), radius: 0.06)
  content((2.3, 4.32), anchor: "south", small[线程束内，32 个通道])
  for i in range(10) {
    rect((0.55 + i * lane, 3.65), (0.55 + i * lane + lane - 0.04, 3.95),
      stroke: 0.5pt + ink, fill: grey)
  }
  for r in range(2) {
    let y = 3.45 - r * 0.28
    for i in range(10) {
      let src = i - calc.pow(2, r)
      if src >= 0 {
        line((0.55 + src * lane + 0.13, y + 0.2), (0.55 + i * lane + 0.13, y),
          stroke: 0.4pt + accent)
      }
    }
  }
  content((2.3, 2.98), anchor: "south", tiny[每轮把距离加倍，工作量 $O(N log N)$，SIMD 利用率高])
  // 第二层：线程块内
  rect((4.9, 2.9), (9.3, 4.25), stroke: 0.8pt + ink, fill: luma(248), radius: 0.06)
  content((7.1, 4.32), anchor: "south", small[线程块内，几个束之间])
  for b in range(4) {
    rect((5.2 + b * 1.0, 3.7), (5.2 + b * 1.0 + 0.8, 3.98), stroke: 0.6pt + ink, fill: grey)
    content((5.6 + b * 1.0, 3.84), tiny[束 #b])
    line((5.6 + b * 1.0, 3.7), (5.6 + b * 1.0, 3.5), stroke: 0.5pt + accent, mark: arrow(accent))
    rect((5.4 + b * 1.0, 3.2), (5.4 + b * 1.0 + 0.4, 3.5), stroke: 0.6pt + accent,
      fill: accent.lighten(85%))
  }
  content((9.4, 3.35), anchor: "west", box(width: 2.2cm, tiny[
    0 号束对这些束和再扫描一次，各束把基值加回去]))
  content((7.1, 2.98), anchor: "south", tiny[共享内存上的两趟算法，和 CPU 上那一步同形])
  // 第三层：块间
  rect((0.3, 1.0), (9.3, 2.45), stroke: 0.8pt + ink, fill: luma(248), radius: 0.06)
  content((4.8, 2.52), anchor: "south", small[线程块之间，经过全局内存])
  let st = ([P], [P], [A], [A], [X], [X], [X], [X])
  for b in range(8) {
    let c = if st.at(b) == [P] { accent } else if st.at(b) == [A] { accent.lighten(55%) }
            else { warn }
    rect((0.6 + b * 1.05, 1.55), (0.6 + b * 1.05 + 0.85, 1.95), stroke: 0.7pt + c,
      fill: c.lighten(85%))
    content((1.02 + b * 1.05, 1.75), tiny[块 #b: #st.at(b)])
  }
  for b in range(3) {
    line((4.95 + b * 1.05, 1.55), (4.3 + b * 1.05, 1.3), (3.9, 1.3), stroke: 0.5pt + accent)
  }
  line((4.95, 1.3), (1.45, 1.3), stroke: 0.5pt + accent, mark: arrow(accent))
  content((5.1, 1.22), anchor: "west", tiny[逐个向前回看：遇到 A 就累加聚合值继续看，遇到 P 就收手])
  content((0, 0.72), anchor: "north-west", box(width: 13.4cm, small[
    三层各用一种实现：束内用工作量 $O(N log N)$ 的朴素形式，块内用两趟形式，
    块间按全局内存读写量分档，先算块内扫描再传播要约 $4n$，只求块和的那一版约 $3n$，
    单趟链式扫描只要约 $2n$。X 表示块和还没算完，A 表示聚合值可用，
    P 表示完整前缀已算好，这三种状态把逐块串行的等待链缩短了。]))
})
