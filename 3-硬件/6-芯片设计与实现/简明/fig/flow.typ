// 从 RTL 到芯片的单向管道。stage 0 管道本身，1 综合的面积与频率，2 版图，
// 3 时序预算，4 验证手段的速度，5 良率与芯粒，6 前五节的结构落在同一块版图上。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let arrow = (end: ">", fill: ink, scale: 0.7)
#let aarrow = (end: ">", fill: accent, scale: 0.7)
#let barrow = (end: ">", fill: bad, scale: 0.7)

// 管道的六个阶段，stage 0、4、以及别处都用它
#let steps = (
  ([RTL 描述], [行为与结构]),
  ([逻辑综合], [用哪些单元]),
  ([布图与布局], [单元的坐标]),
  ([时钟树与布线], [导线的走法]),
  ([版图与掩模], [每层的几何]),
  ([晶圆与封装], [不能再改]),
)
#let bw = 2.95     // 一个阶段的宽度
#let bg = 0.45     // 阶段之间的空隙
#let pipe(y0, h: 1.25, sub: true, highlight: none) = {
  import draw: *
  for (k, (n, s)) in steps.enumerate() {
    let x = k * (bw + bg)
    let on = highlight == none or highlight == k
    rect((x, y0), (x + bw, y0 + h), radius: 0.12,
      fill: if on { accent.lighten(88%) } else { luma(245) },
      stroke: (if on { 1.4pt + accent } else { 1pt + luma(170) }))
    content((x + bw / 2, y0 + (if sub { 0.82 } else { 0.5 }) * h),
      text(size: 8.5pt, weight: "bold", fill: if on { accent } else { luma(130) }, n))
    if sub { content((x + bw / 2, y0 + 0.33 * h), text(size: 7.5pt, s)) }
    if k + 1 < steps.len() {
      line((x + bw, y0 + h / 2), (x + bw + bg, y0 + h / 2), stroke: 1.3pt + ink, mark: arrow)
    }
  }
}
#let W = steps.len() * (bw + bg) - bg

#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    pipe(0)
    // 上方：还能改的东西越来越少
    line((0, 2.0), (W, 2.0), (W, 2.3), (0, 3.1), close: true,
      fill: accent.lighten(80%), stroke: 0.8pt + accent)
    content((W / 2, 2.4), text(size: 8.5pt, fill: accent)[还能改的东西越来越少])
    // 下方：改一次的代价越来越大
    line((0, -0.9), (W, -0.9), (W, -2.3), (0, -1.3), close: true,
      fill: bad.lighten(85%), stroke: 0.8pt + bad)
    content((W / 2, -1.4), text(size: 8.5pt, fill: bad)[发现问题以后重做一遍的代价越来越大])
    let note(k, t) = content((k * (bw + bg) + bw / 2, -2.75), text(size: 7.5pt, fill: bad, t))
    note(0, [改几行代码，\ 重跑几分钟])
    note(2, [重做布局布线，\ 几小时到几天])
    note(4, [重做掩模，几周，\ 百万美元量级])
    content((W / 2, 3.6), text(size: 9pt)[每一步都把一部分自由度换成确定的几何，而且只能往右走])
  } else if stage == 1 {
    // 面积随目标频率上升，接近某个频率时趋于无穷
    let fmin = 0.4
    let fasy = 1.82
    let px(f) = (f - fmin) * 6.4
    let area(f) = 0.8 + 0.5 * f / (1 - 0.55 * f)
    let py(a) = a * 0.95
    // 坐标轴
    line((0, 0), (px(1.95), 0), stroke: 1.2pt + ink, mark: arrow)
    line((0, 0), (0, 7.4), stroke: 1.2pt + ink, mark: arrow)
    content((px(1.95) / 2, -1.0), text(size: 8.5pt)[综合时给定的目标频率])
    content((-0.5, 3.7), angle: 90deg, text(size: 8.5pt)[综合得到的面积])
    for f in (0.5, 0.8, 1.1, 1.4, 1.7) {
      line((px(f), 0), (px(f), -0.18), stroke: 1pt + ink)
      content((px(f), -0.45), text(size: 7.5pt, str(f) + " GHz"))
    }
    // 曲线
    let pts = ()
    let f = 0.45
    while f < 1.70 and area(f) < 7.1 { pts.push((px(f), py(area(f)))); f = f + 0.02 }
    line(..pts, stroke: 1.8pt + accent)
    // 渐近线
    line((px(fasy), 0), (px(fasy), 7.0), stroke: (paint: bad, thickness: 1.1pt, dash: "dashed"))
    content((px(fasy), 7.4), text(size: 7.5pt, fill: bad)[再多的面积也做不到这个频率])
    // 三个点
    let dot(f, lab, dy) = {
      circle((px(f), py(area(f))), radius: 0.16, fill: accent, stroke: none)
      content((px(f) - 0.3, py(area(f)) + dy), anchor: "east", text(size: 8pt, lab))
    }
    dot(0.8, [约束很松，面积最小], 0.55)
    dot(1.25, [常用的工作点], 0.6)
    circle((px(1.55), py(area(1.55))), radius: 0.16, fill: bad, stroke: none)
    content((px(1.55) - 0.35, py(area(1.55))), anchor: "east",
      text(size: 8pt, fill: bad)[过约束以后，频率只多 7%，\ 面积多了三成])
  } else if stage == 2 {
    // 一块芯片的版图
    let D = 8.0
    rect((0, 0), (D, D), stroke: 1.5pt + ink, fill: white)
    // 四周的输入输出单元
    for k in range(9) {
      let t = 0.35 + k * 0.85
      rect((t, D - 0.55), (t + 0.5, D - 0.1), fill: luma(205), stroke: 0.6pt + ink)
      rect((t, 0.1), (t + 0.5, 0.55), fill: luma(205), stroke: 0.6pt + ink)
      rect((0.1, t), (0.55, t + 0.5), fill: luma(205), stroke: 0.6pt + ink)
      rect((D - 0.55, t), (D - 0.1, t + 0.5), fill: luma(205), stroke: 0.6pt + ink)
    }
    // 电源环与电源条
    rect((0.9, 0.9), (D - 0.9, D - 0.9), stroke: 2.6pt + accent.lighten(35%))
    for x in (2.6, 4.0, 5.4) {
      line((x, 0.9), (x, D - 0.9), stroke: 2.2pt + accent.lighten(55%))
    }
    // 两个 SRAM 宏
    for (x0, x1) in ((1.25, 3.35), (4.65, 6.75)) {
      rect((x0, 4.9), (x1, 6.8), fill: luma(228), stroke: 1.2pt + ink)
      content(((x0 + x1) / 2, 5.85), text(size: 8pt)[SRAM 宏])
    }
    // 标准单元行
    for k in range(7) {
      let y = 1.35 + k * 0.45
      line((1.25, y), (6.75, y), stroke: 0.5pt + luma(170))
      let x = 1.3
      let i = 0
      while x < 6.5 {
        let w = (0.3, 0.55, 0.4, 0.7).at(calc.rem(i + k, 4))
        rect((x, y), (x + w, y + 0.32), fill: luma(248), stroke: 0.5pt + luma(120))
        x = x + w + 0.08
        i = i + 1
      }
    }
    // 时钟树
    line((4.0, 0.95), (4.0, 2.72), stroke: 1.8pt + accent)
    line((2.0, 2.72), (6.0, 2.72), stroke: 1.8pt + accent)
    for x in (2.0, 6.0) {
      line((x, 1.72), (x, 3.72), stroke: 1.6pt + accent)
      for y in (1.72, 3.72) {
        line((x - 0.7, y), (x + 0.7, y), stroke: 1.3pt + accent)
        for xx in (x - 0.7, x + 0.7) { circle((xx, y), radius: 0.13, fill: accent, stroke: none) }
      }
    }
    // 右侧说明
    let cal(y, t, from) = {
      content((D + 0.8, y), anchor: "west", text(size: 8pt, t))
      line(from, (D + 0.65, y), stroke: 0.8pt + luma(120))
    }
    cal(7.6, [输入输出单元与焊盘排在四周，\ 它们的数量决定了芯片的最小尺寸], (D - 0.3, 7.0))
    cal(6.0, [SRAM 宏的形状由存储器编译器定下，\ 只能整块摆放和旋转], (6.7, 6.3))
    cal(4.4, [电源环和电源条先占掉一部分布线资源], (5.4, 4.3))
    cal(2.9, [时钟树要把同一个时钟\ 同时送到每个触发器], (6.7, 2.72))
    cal(1.3, [标准单元按行对齐，行高一致，\ 一行里挨着排], (6.75, 1.6))
    content((D / 2, -0.7), text(size: 8.5pt)[到这一步，电路里的每样东西都有了坐标和尺寸])
  } else if stage == 3 {
    // 一条路径的时序预算：综合时的估计、布线之后、修改之后
    let sc = 0.0062
    let segs = (
      ([寄存器], luma(215)),
      ([逻辑], accent.lighten(60%)),
      ([导线], accent),
      ([时钟偏斜], bad.lighten(55%)),
      ([建立时间], luma(170)),
    )
    let rows = (
      ([综合时的估计], (100, 750, 50, 0, 25), [余量 +75 ps]),
      ([布线之后], (100, 750, 350, 80, 25), [余量 −305 ps]),
      ([修改之后], (100, 600, 200, 60, 25), [余量 +15 ps]),
    )
    // 时钟周期
    line((1000 * sc, -0.5), (1000 * sc, 6.1), stroke: (paint: ink, thickness: 1.2pt, dash: "dashed"))
    content((1000 * sc, 6.45), text(size: 8.5pt)[时钟周期 1000 ps])
    for (r, (title, ds, note)) in rows.enumerate() {
      let y = 4.6 - r * 1.5
      content((-0.25, y + 0.4), anchor: "east", text(size: 8.5pt, weight: "bold", title))
      let x = 0.0
      for (k, d) in ds.enumerate() {
        if d > 0 {
          let w = d * sc
          rect((x, y), (x + w, y + 0.8), fill: segs.at(k).at(1), stroke: 0.7pt + ink)
          if d >= 200 {
            content((x + w / 2, y + 0.4),
              text(size: 7.5pt, fill: if k == 2 { white } else { ink }, str(d)))
          }
          x = x + w
        }
      }
      content((calc.max(x, 1000 * sc) + 0.3, y + 0.4), anchor: "west",
        text(size: 8.5pt, fill: if r == 1 { bad } else { accent }, note))
    }
    // 图例
    for (k, (n, f)) in segs.enumerate() {
      let x = (0.0, 1.55, 2.95, 4.3, 6.15).at(k)
      rect((x, -1.5), (x + 0.4, -1.1), fill: f, stroke: 0.7pt + ink)
      content((x + 0.52, -1.3), anchor: "west", text(size: 7.5pt, n))
    }
    content((0, -2.2), anchor: "west",
      text(size: 8pt)[各段的长度是皮秒。综合时只能估计导线，布线以后导线和时钟偏斜都变成了实数。])
  } else if stage == 4 {
    // 验证手段：横轴每秒能跑多少周期，纵轴能查出什么
    let px(v) = (calc.log(v) - 1) * 1.25
    let bands = ((1.6, [只保证功能]), (3.6, [周期准确]), (5.6, [带真实的延迟]))
    line((0, 0.4), (px(2e9), 0.4), stroke: 1.2pt + ink, mark: arrow)
    content((px(3e4), -0.45), text(size: 8.5pt)[每秒能跑多少个时钟周期（对数）])
    for v in (1e2, 1e4, 1e6, 1e8) {
      line((px(v), 0.4), (px(v), 0.22), stroke: 1pt + ink)
      content((px(v), -0.02), text(size: 7.5pt, raw("10") + super(str(calc.round(calc.log(v))))))
    }
    for (y, lab) in bands {
      line((0, y), (px(2e9), y), stroke: (paint: luma(200), thickness: 0.8pt, dash: "dotted"))
      content((-0.4, y), anchor: "east", text(size: 8pt, fill: accent, lab))
    }
    let dot(v, y, lab, time, dy) = {
      circle((px(v), y), radius: 0.17, fill: accent, stroke: none)
      content((px(v), y + dy), text(size: 8pt, lab))
      content((px(v), y + dy - 0.5), text(size: 7pt, fill: luma(100), time))
    }
    circle((px(1e1), 5.6), radius: 0.17, fill: accent, stroke: none)
    content((px(1e1) + 0.3, 5.85), anchor: "west", text(size: 8pt)[布局后的网表仿真])
    content((px(1e1) + 0.3, 5.35), anchor: "west", text(size: 7pt, fill: luma(100))[二十亿个周期要跑几年])
    dot(1e3, 3.6, [事件驱动的 RTL 仿真], [要二十多天], 0.8)
    dot(3e5, 3.6, [周期仿真], [要两个小时], -0.55)
    dot(2e6, 5.6, [硬件仿真器], [要十几分钟], 0.8)
    dot(2e7, 3.6, [FPGA 原型], [要一百秒], 0.8)
    dot(2e8, 1.6, [指令集模拟器], [不数周期，只保证算得对], 0.8)
    circle((px(1e9), 1.6), radius: 0.17, fill: bad, stroke: none)
    content((px(1e9) + 0.35, 1.3), anchor: "west", text(size: 8pt, fill: bad)[真实的芯片])
    content((px(1e9) + 0.35, 0.85), anchor: "west", text(size: 7pt, fill: bad)[只要两秒，但看不见内部])
    content((px(1e4), 7.5), anchor: "west",
      text(size: 8.5pt)[越往右跑得越快，越往上越接近真实的芯片，没有一种办法同时做到两样])
  } else if stage == 5 {
    // 左：良率随面积下降；右：拆成芯粒
    let px(a) = a * 0.95
    let py(y) = y * 5.4
    line((0, 0), (px(9.6), 0), stroke: 1.2pt + ink, mark: arrow)
    line((0, 0), (0, 5.9), stroke: 1.2pt + ink, mark: arrow)
    content((px(4.8), -1.0), text(size: 8.5pt)[一颗芯片的面积（平方厘米）])
    content((-2.0, py(0.5)), angle: 90deg, text(size: 8.5pt)[良率])
    for a in (2, 4, 6, 8) {
      line((px(a), 0), (px(a), -0.18), stroke: 1pt + ink)
      content((px(a), -0.45), text(size: 7.5pt, str(a)))
    }
    for y in (0.5, 1.0) {
      line((0, py(y)), (-0.18, py(y)), stroke: 1pt + ink)
      content((-0.3, py(y)), anchor: "east", text(size: 7.5pt, str(calc.round(y * 100)) + "%"))
    }
    let pts = ()
    let a = 0.0
    while a <= 9.4 { pts.push((px(a), py(calc.exp(-0.1 * a)))); a = a + 0.1 }
    line(..pts, stroke: 1.8pt + accent)
    for (a, lab, dx, dy) in ((1, [1 平方厘米，90%], 0.3, 0.55), (4, [4 平方厘米，67%], 0.3, 0.55),
        (8, [8 平方厘米，45%], -0.3, -0.6)) {
      circle((px(a), py(calc.exp(-0.1 * a))), radius: 0.15, fill: accent, stroke: none)
      content((px(a) + dx, py(calc.exp(-0.1 * a)) + dy),
        anchor: if dx > 0 { "west" } else { "east" }, text(size: 7.5pt, lab))
    }
    content((px(4.8), 6.6), text(size: 8.5pt)[缺陷密度取每平方厘米 0.1 个])
    // 右边：一块大芯片与四块芯粒
    group({
      translate((12.0, 0))
      rect((0, 3.0), (2.6, 5.6), fill: luma(235), stroke: 1.3pt + ink)
      content((1.3, 4.3), text(size: 8pt)[一块 \ 800 平方毫米])
      content((3.0, 4.3), anchor: "west", text(size: 8pt)[良率 45%，每片 \ 300 毫米晶圆约 40 颗])
      // 基板上的四块芯粒加一个存储堆栈
      rect((-0.4, -0.4), (6.4, 2.2), radius: 0.1, fill: luma(248), stroke: 1.2pt + luma(150))
      content((3.0, -0.75), text(size: 7.5pt, fill: luma(100))[封装基板或中介层])
      for k in range(4) {
        let x = k * 1.3
        rect((x, 0.2), (x + 1.1, 1.6), fill: accent.lighten(80%), stroke: 1.3pt + accent)
        content((x + 0.55, 0.9), text(size: 7.5pt, fill: accent)[200])
        if k < 3 {
          line((x + 1.1, 0.9), (x + 1.3, 0.9), stroke: 1.2pt + accent)
        }
      }
      rect((5.3, 0.2), (6.1, 1.6), fill: luma(225), stroke: 1.2pt + ink)
      content((5.7, 0.9), text(size: 7pt)[存储 \ 堆栈])
      content((3.0, 2.7), text(size: 8pt, fill: accent)[四块 200 平方毫米的芯粒，良率 82%，同样一片晶圆够做约 70 套])
    })
  } else if stage == 6 {
    // 前五节的结构落在同一块版图上
    let D = 8.0
    rect((0, 0), (D, D), stroke: 1.5pt + ink, fill: white)
    for k in range(9) {
      let t = 0.35 + k * 0.85
      rect((t, 0.1), (t + 0.5, 0.55), fill: luma(205), stroke: 0.6pt + ink)
      rect((0.1, t), (0.55, t + 0.5), fill: luma(205), stroke: 0.6pt + ink)
      rect((D - 0.55, t), (D - 0.1, t + 0.5), fill: luma(205), stroke: 0.6pt + ink)
      rect((t, D - 0.55), (t + 0.5, D - 0.1), fill: luma(205), stroke: 0.6pt + ink)
    }
    // 两个核
    for (k, x0) in (0.9, 4.1).enumerate() {
      rect((x0, 4.6), (x0 + 3.0, 7.2), fill: accent.lighten(90%), stroke: 1.3pt + accent)
      content((x0 + 1.5, 6.9), text(size: 8pt, fill: accent)[核 #k])
      for j in range(5) {
        line((x0 + 0.4 + j * 0.6, 4.95), (x0 + 0.4 + j * 0.6, 6.4), stroke: 2.4pt + accent.lighten(40%))
      }
      content((x0 + 1.5, 4.78), text(size: 7pt, fill: accent)[流水线寄存器])
    }
    // 共享的缓存
    rect((0.9, 2.2), (7.1, 4.1), fill: luma(228), stroke: 1.3pt + ink)
    content((4.0, 3.15), text(size: 8pt)[共享缓存的 SRAM 宏])
    // 路由器
    for k in range(4) {
      let x = 0.95 + k * 1.6
      rect((x, 1.05), (x + 0.8, 1.75), fill: accent.lighten(75%), stroke: 1.1pt + accent)
      if k < 3 { line((x + 0.8, 1.4), (x + 1.6, 1.4), stroke: 1.2pt + accent) }
    }
    content((3.6, 0.78), text(size: 7.5pt, fill: accent)[路由器与它们之间的链路])
    let cal(y, t, from) = {
      content((D + 0.8, y), anchor: "west", text(size: 8pt, t))
      line(from, (D + 0.65, y), stroke: 0.8pt + luma(120))
    }
    cal(7.5, [核是整块复制的，面积线性增长，\ 良率却随面积指数下降], (7.1, 6.8))
    cal(5.6, [流水线每深一级，就多一排触发器，\ 时钟树也要多驱动它们一次], (7.1, 5.3))
    cal(3.6, [缓存的容量翻倍，面积跟着翻倍，\ 而阵列的读出时间限制着主频], (7.1, 3.4))
    cal(1.7, [路由器要占面积，长链路要占布线层，\ 还要在路上插缓冲器], (6.35, 1.4))
    cal(0.2, [对外的接口由引脚和封装定下，\ 不随工艺一起缩小], (7.9, 1.2))
    content((D / 2, -0.9), text(size: 8.5pt)[前面五节讲的每一样东西，最后都要在这块版图上占一块地方])
  }
})
