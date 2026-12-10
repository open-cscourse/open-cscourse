// 变换层次：一个问题从提出到算出来要经过的几层，以及在哪一层动手。
// stage 0 梯子本身，1 基因组分析的瓶颈，2 把过滤搬到数据所在的地方，3 量子计算换掉最底下两层，4 代价与社会。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)

#let names = ([问题], [算法], [程序与数据结构], [运行时与操作系统], [指令集], [微结构], [电路], [器件])

#canvas(length: 0.8cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  let ma = (end: ">", fill: accent, scale: 0.7)
  let mb = (end: ">", fill: bad, scale: 0.7)

  let ladder(x, w, hi: (), col: accent) = {
    for (i, n) in names.enumerate() {
      let y = -i * 1.05
      let on = hi.contains(i)
      rect((x, y), (x + w, y + 0.85), radius: 0.06,
        stroke: (if on { 1.4pt + col } else { 1pt + ink.lighten(35%) }),
        fill: if on { col.lighten(65%) } else { luma(246) })
      content((x + w / 2, y + 0.425), text(size: 8pt, n))
    }
  }

  if stage == 0 {
    ladder(0, 4.6)
    line((-0.7, 0.85), (-0.7, -7.5), stroke: 1.3pt + ink, mark: m)
    content((-1.0, -3.3), anchor: "east", text(size: 8.5pt)[一个问题\ 从提出\ 到算出来])
    content((5.4, 0.4), anchor: "west", text(size: 8pt, fill: accent)[要算的到底是什么])
    content((5.4, -1.7), anchor: "west", text(size: 8pt, fill: accent)[用什么办法算，做多少次运算、搬多少字节])
    content((5.4, -3.8), anchor: "west", text(size: 8pt, fill: accent)[谁来安排内存、线程和设备])
    content((5.4, -5.9), anchor: "west", text(size: 8pt, fill: accent)[每一次运算与每一次搬运真正花掉多少时间和能量])
    content((4.6, -8.6), text(size: 8.5pt)[任何加速都是在这串层次里挑一层或几层动手，])
    content((4.6, -9.3), text(size: 8.5pt)[挑得对不对，取决于瓶颈落在哪一层])
  } else if stage == 1 {
    let steps = (
      ([测序], [把 DNA 打成几亿条短读段，每条一两百个碱基]),
      ([映射], [给每条读段在三十亿个碱基的参考序列上找位置]),
      ([比对], [逐个碱基算编辑距离，确认到底对不对得上]),
      ([变异检测], [把对齐的结果汇总，找出与参考不同的地方]),
    )
    for (i, s) in steps.enumerate() {
      let (name, what) = s
      let y = -i * 1.45
      rect((0, y), (2.4, y + 1.0), radius: 0.08, stroke: 1.2pt + accent,
        fill: if i == 1 or i == 2 { accent.lighten(60%) } else { accent.lighten(88%) })
      content((1.2, y + 0.5), text(size: 8pt, name))
      content((2.8, y + 0.5), anchor: "west", text(size: 8pt, what))
      if i < 3 { line((1.2, y), (1.2, y - 0.45), stroke: 1pt + ink, mark: m) }
    }
    content((6.2, -5.5), text(size: 8.5pt, fill: bad)[深色这两步吃掉绝大部分时间。瓶颈不在算得慢，而在候选位置太多：])
    content((6.2, -6.2), text(size: 8.5pt)[绝大多数候选一比就被否掉，却都付了一次完整比对的代价])
  } else if stage == 2 {
    // 先过滤再比对，以及把过滤搬到数据所在的地方
    rect((0, 0), (3.0, 1.1), radius: 0.08, stroke: 1.2pt + ink, fill: luma(244))
    content((1.5, 0.55), text(size: 8pt)[几亿个候选])
    line((3.0, 0.55), (4.0, 0.55), stroke: 1.2pt + ink, mark: m)
    rect((4.0, 0), (7.4, 1.1), radius: 0.08, stroke: 1.3pt + accent, fill: accent.lighten(62%))
    content((5.7, 0.55), text(size: 8pt)[便宜的过滤])
    content((5.7, -0.5), text(size: 7.5pt, fill: accent)[用几条很快就能算的必要条件])
    content((5.7, -1.1), text(size: 7.5pt, fill: accent)[把明显不可能的先扔掉])
    line((7.4, 0.55), (8.4, 0.55), stroke: 1.2pt + ink, mark: m)
    rect((8.4, 0), (11.4, 1.1), radius: 0.08, stroke: 1.2pt + bad, fill: bad.lighten(85%))
    content((9.9, 0.55), text(size: 8pt, fill: bad)[昂贵的精确比对])
    content((9.9, -0.5), text(size: 7.5pt, fill: bad)[只剩很少一部分])
    // 第二层：搬到数据那边
    content((5.7, -2.6), text(size: 8.5pt)[再往下一层：这些数据本来就躺在存储里])
    rect((0.8, -5.2), (5.2, -3.4), radius: 0.1, stroke: 1.2pt + ink, fill: luma(244))
    content((3.0, -4.3), text(size: 8pt)[固态盘或内存])
    rect((7.8, -5.2), (11.4, -3.4), radius: 0.1, stroke: 1.2pt + ink, fill: luma(244))
    content((9.6, -4.3), text(size: 8pt)[处理器])
    line((5.2, -4.3), (7.8, -4.3), stroke: 2.4pt + bad, mark: (start: ">", end: ">", fill: bad, scale: 0.8))
    content((6.5, -3.0), text(size: 8pt, fill: bad)[几百 GB 要全搬过去])
    rect((1.4, -6.5), (4.6, -5.6), radius: 0.08, stroke: 1.2pt + accent, fill: accent.lighten(62%))
    content((3.0, -6.05), text(size: 7.5pt)[把过滤放在这里])
    line((3.0, -5.6), (3.0, -5.2), stroke: 1.1pt + accent, mark: ma)
    content((6.2, -7.4), text(size: 8.5pt)[过滤逻辑很简单，而要过滤的数据很大，所以应该让计算去找数据，而不是反过来])
  } else if stage == 3 {
    ladder(0, 4.6, hi: (0,), col: accent)
    ladder(8.4, 4.6, hi: (1, 4, 5, 6, 7), col: bad)
    rect((8.4, 0), (13.0, 0.85), radius: 0.06, stroke: 1.4pt + accent, fill: accent.lighten(65%))
    content((10.7, 0.425), text(size: 8pt)[问题])
    content((2.3, 1.4), text(size: 8.5pt)[今天的计算机])
    content((10.7, 1.4), text(size: 8.5pt, fill: bad)[量子计算机])
    content((6.5, -1.2), text(size: 8pt)[同一个问题])
    line((4.8, -0.6), (8.2, -0.6), stroke: 1pt + ink.lighten(30%))
    content((6.5, -3.4), text(size: 8pt, fill: bad)[只有最上面那层\ 是共同的：连能\ 写出什么样的算法\ 都要重来])
    content((6.5, -8.6), text(size: 8.5pt)[所以要先问：这个问题有没有一个真正用得上量子特性的算法，])
    content((6.5, -9.3), text(size: 8.5pt)[以及今天这些会出错的比特，撑不撑得到那个算法跑完])
  } else if stage == 4 {
    let gates = (
      [这个瓶颈是真的吗：先测量，再动手],
      [基线公不公平：和调好的实现比，不和随手写的比],
      [收益在什么范围成立：换个规模、换批数据还成立吗],
      [代价算全了没有：面积、功耗、精度、开发与移植],
      [别人能不能照着做出来],
    )
    for (i, g) in gates.enumerate() {
      let w = 9.6 - i * 0.9
      let y = -i * 1.3
      rect((5.0 - w / 2, y), (5.0 + w / 2, y + 0.95), radius: 0.08, stroke: 1.2pt + accent,
        fill: accent.lighten(88% - i * 7%))
      content((5.0, y + 0.475), text(size: 8pt, g))
      if i < 4 { line((5.0, y), (5.0, y - 0.35), stroke: 1pt + ink, mark: m) }
    }
    content((5.0, -6.3), text(size: 8.5pt)[一个"把什么搬到哪一层"的主张，要过这几关才算数。])
    content((5.0, -7.0), text(size: 8.5pt)[读论文、做评审和自己做设计，问的是同一串问题])
  }
})
