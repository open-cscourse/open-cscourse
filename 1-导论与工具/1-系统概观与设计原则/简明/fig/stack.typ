// 计算机是一叠机器。stage 0 各层的状态与一步，1 抽象会漏，2 全书地图，3 分层减少连接。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let light = accent.lighten(88%)
#let mk(c) = (end: ">", fill: c, scale: 0.65)
#let bx(a, b, label, fl: white, sc: ink, sz: 9pt, w: 1.2pt, bold: false) = {
  import draw: *
  rect(a, b, fill: fl, stroke: w + sc, radius: 0.1)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: sz, fill: sc, weight: if bold { "bold" } else { "regular" }, label))
}
// 自下而上的六层：名字、状态、一步
#let layers = (
  ([器件与电路], [电压与电荷], [一级门的延迟，约十皮秒]),
  ([数字逻辑与微结构], [触发器与寄存器], [一个时钟周期，约 0.3 纳秒]),
  ([指令集], [PC、寄存器与内存], [一条指令]),
  ([操作系统], [进程、地址空间与文件], [一次系统调用]),
  ([语言与运行时], [变量、对象与调用栈], [一条语句或一次调用]),
  ([应用], [文档、网页与模型参数], [一次请求]),
)
#let H = 0.95
#let G = 0.4
#let y0(i) = i * (H + G)
#canvas(length: 0.8cm, {
  import draw: *
  if stage in (0, 1) {
    let W = 12.6
    if stage == 0 {
      content((1.6, y0(6) + 0.1), text(size: 8pt, weight: "bold")[层])
      content((5.6, y0(6) + 0.1), text(size: 8pt, weight: "bold")[状态])
      content((10.0, y0(6) + 0.1), text(size: 8pt, weight: "bold")[走一步])
    }
    for (i, l) in layers.enumerate() {
      let (n, s, st) = l
      let y = y0(i)
      let fl = if stage == 1 { white } else { white }
      rect((0, y), (W, y + H), radius: 0.1, stroke: 1.2pt + ink, fill: fl)
      content((0.25, y + H / 2), anchor: "west", text(weight: "bold", n))
      if stage == 0 {
        content((4.0, y + H / 2), anchor: "west", text(size: 8pt, s))
        content((7.7, y + H / 2), anchor: "west", text(size: 8pt, st))
      }
      if i > 0 {
        line((0.6, y - G / 2), (W - 0.6, y - G / 2), stroke: 3pt + accent)
      }
    }
    if stage == 0 {
      let yi = y0(2) - G / 2
      content((W + 0.3, yi), anchor: "west", text(size: 7.5pt, fill: accent)[上层只看见接口，看不见下面的实现])
      let yj = y0(4) - G / 2
      content((W + 0.3, yj), anchor: "west", text(size: 7.5pt, fill: accent)[系统调用也是一层接口])
    } else {
      // 三处从下面漏上来的细节：文字写在来源层里，箭头沿右侧三条通道上升到应用层
      let leaks = (
        (1, [缓存使同样的计算因访问顺序不同而快慢相差十几倍], 14.4),
        (2, [位宽有限，整数会绕回，0.1 加 0.2 不等于 0.3], 13.8),
        (3, [一次缺页要等磁盘，比一次访存慢上千倍], 13.2),
      )
      let ytop = y0(5) + H / 2
      for (k, lab, x) in leaks {
        let y = y0(k) + H / 2
        content((4.0, y), anchor: "west", text(size: 8pt, fill: bad, lab))
        line((W, y), (x, y), (x, ytop), (W, ytop), stroke: 1.3pt + bad, mark: mk(bad))
        circle((W, y), radius: 0.09, fill: bad, stroke: none)
      }
      content((4.0, y0(5) + H / 2), anchor: "west", text(size: 8pt, fill: bad)[上面的程序没有写错，却会碰到这些现象])
    }
  } else if stage == 2 {
    // 左边：计算机系统基础；右边：智能计算
    let L = ((0, [数字逻辑、处理器与存储], [3]), (1, [指令集], [2]), (2, [操作系统、网络与分布式系统], [4]),
             (3, [数据表示、语言、编译与链接], [2]))
    let R = ((0, [GPU 与 AI 加速器], [5、7]), (1, [算子与核函数], [7]), (2, [框架与 AI 编译器], [7]),
             (3, [模型与算法], [6]))
    let w = 7.0
    let xr = 10.0
    content((w / 2, -0.8), text(weight: "bold")[计算机系统基础])
    content((xr + w / 2, -0.8), text(weight: "bold", fill: accent)[智能计算])
    for (i, n, ch) in L {
      let y = y0(i)
      rect((0, y), (w, y + H), radius: 0.1, stroke: 1.2pt + ink, fill: white)
      content((0.25, y + H / 2), anchor: "west", n)
      content((w - 0.25, y + H / 2), anchor: "east", text(size: 7.5pt)[第 #ch 章])
    }
    for (i, n, ch) in R {
      let y = y0(i)
      rect((xr, y), (xr + w, y + H), radius: 0.1, stroke: 1.2pt + accent, fill: light)
      content((xr + 0.25, y + H / 2), anchor: "west", text(fill: accent, n))
      content((xr + w - 0.25, y + H / 2), anchor: "east", text(size: 7.5pt, fill: accent)[第 #ch 章])
    }
    // 第 5 章：并行与加速，贯穿左边的几层
    rect((w + 0.4, y0(0)), (w + 1.5, y0(3) + H), radius: 0.15, stroke: 1.2pt + ink, fill: luma(235))
    content((w + 0.95, (y0(0) + y0(3) + H) / 2), box(width: 0.5cm, align(center, text(size: 8pt)[并 \ 行 \ 与 \ 加 \ 速 \ \ 第 \ 5 \ 章])))
    // 第 8 章：训练与推理系统，压在两叠之上
    let yt = y0(4)
    rect((0, yt), (xr + w, yt + H), radius: 0.1, stroke: 1.4pt + accent, fill: accent.lighten(70%))
    content(((xr + w) / 2, yt + H / 2), text(fill: ink, weight: "bold")[训练与推理系统让成千上万块加速器协同工作（第 8 章）])
    // 右边整体建在左边之上
    line((w + 1.6, y0(2) + H / 2), (xr - 0.1, y0(2) + H / 2), stroke: 1.2pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.6))
  } else if stage == 3 {
    // 左：六个部件两两相连；右：分成六层，只有相邻层之间有接口
    let n = 6
    let r = 2.2
    let pts = range(n).map(k => (r * calc.cos((90 + 60 * k) * 1deg), r * calc.sin((90 + 60 * k) * 1deg)))
    for i in range(n) {
      for j in range(i + 1, n) {
        line(pts.at(i), pts.at(j), stroke: 0.9pt + bad)
      }
    }
    for p in pts {
      circle(p, radius: 0.38, fill: white, stroke: 1.2pt + ink)
    }
    content((0, -3.2), [两两相连：15 条连接])
    content((0, -3.8), text(size: 7.5pt)[n 个部件最多有 n(n − 1)/2 条])
    let x = 5.2
    for k in range(n) {
      let y = -2.3 + k * 0.85
      rect((x, y), (x + 3.4, y + 0.55), radius: 0.08, stroke: 1.2pt + ink, fill: white)
      if k > 0 { line((x + 0.4, y - 0.15), (x + 3.0, y - 0.15), stroke: 2.5pt + accent) }
    }
    content((x + 1.7, -3.2), [分层：5 个接口])
    content((x + 1.7, -3.8), text(size: 7.5pt)[n 层只有 n − 1 个])
  }
})
