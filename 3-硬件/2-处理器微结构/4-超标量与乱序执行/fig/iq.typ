// 发射队列的唤醒与选择：KERNEL 在第 7 个周期开始选择之前的快照。蓝色是这一步新加入的选择逻辑与唤醒总线。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

// 指令、源 1、就绪、源 2、就绪、目的
#let rows = (
  ("addi p34,p33,1", "p33", 0, "p0", 1, "p34"),
  ("mul p36,p35,p35", "p35", 1, "p35", 1, "p36"),
  ("addi p37,p36,2", "p36", 0, "p0", 1, "p37"),
  ("mul p39,p38,p38", "p38", 0, "p38", 0, "p39"),
  ("addi p40,p39,3", "p39", 0, "p0", 1, "p40"),
  ("lw p41,12(p0)", "p0", 1, "p0", 1, "p41"),
)
#let picked = (1, 5)

#canvas(length: 0.6cm, {
  import draw: *
  let RH = 1.2
  let Y(i) = -(i + 1) * RH          // 第 i 行（0 起）中心
  let xs = (0, 5.0, 6.8, 8.3, 10.1, 11.6, 13.4)  // 列边界
  let cx(k) = (xs.at(k) + xs.at(k + 1)) / 2
  let arr(..pts) = line(..pts, stroke: 1.1pt + accent, mark: (end: ">", fill: accent, scale: 0.6))

  // 标题
  content((0, 1.6), anchor: "west", text(weight: "bold")[发射队列]);
  content((3.2, 1.6), anchor: "west", text(size: 6.5pt, fill: luma(100))[（第 7 个周期开始选择之前，最老的在上）])
  // 被选中的行
  for i in picked {
    rect((-0.2, Y(i) - RH / 2 + 0.06), (13.6, Y(i) + RH / 2 - 0.06), radius: 0.1, stroke: 1.4pt + accent, fill: accent.lighten(88%))
  }
  // 表头与横线
  for (k, h) in ([指令], [源 1], [就绪], [源 2], [就绪], [目的]).enumerate() {
    content((if k == 0 { 0.2 } else { cx(k) }, 0), anchor: if k == 0 { "west" } else { "center" }, text(weight: "bold", h))
  }
  line((-0.2, -RH / 2), (13.6, -RH / 2), stroke: 0.8pt + ink)
  line((-0.2, Y(5) - RH / 2), (13.6, Y(5) - RH / 2), stroke: 0.8pt + ink)
  for i in range(5) {
    if not (i in picked or i + 1 in picked) { line((-0.2, Y(i) - RH / 2), (13.6, Y(i) - RH / 2), stroke: 0.4pt + luma(200)) }
  }
  for (i, r) in rows.enumerate() {
    content((0.2, Y(i)), anchor: "west", raw(r.at(0)))
    content((cx(1), Y(i)), raw(r.at(1)))
    content((cx(3), Y(i)), raw(r.at(3)))
    content((cx(5), Y(i)), raw(r.at(5)))
    for k in (2, 4) {
      let v = r.at(k)
      content((cx(k), Y(i)), text(weight: if v == 1 { "bold" } else { "regular" }, fill: if v == 1 { ink } else { luma(130) }, [#v]))
    }
  }

  // 左：选择逻辑
  rect((-8.4, Y(5) - 0.2), (-2.8, Y(1) + 0.2), radius: 0.12, stroke: 1.6pt + accent, fill: accent.lighten(88%))
  content((-5.6, (Y(5) + Y(1)) / 2), align(center, text(fill: accent)[
    *选择逻辑*\ #text(size: 6.5pt)[从就绪的表项里\ 按从老到新最多挑两条\ 访存单元和乘法器\ 每周期各只收一条]]))
  for i in picked {
    arr((-2.8, Y(i)), (-0.2, Y(i)))
    content((-1.5, Y(i) + 0.4), text(size: 6.5pt, fill: accent)[选中])
  }

  // 右：唤醒总线
  let bx = 15.6
  line((bx, 0.6), (bx, Y(5) - RH / 2), stroke: 2pt + accent)
  content((bx, 1.6), text(weight: "bold", fill: accent)[唤醒总线])
  // p38 的广播
  rect((bx - 0.85, Y(3) - 0.4), (bx + 0.85, Y(3) + 0.4), radius: 0.15, stroke: 1.2pt + accent, fill: white)
  content((bx, Y(3)), text(fill: accent, raw("p38")))
  let yl = Y(3) - 0.72
  line((bx, yl), (cx(2), yl), stroke: 1.1pt + accent)
  arr((cx(2), yl), (cx(2), Y(3) - 0.33))
  arr((cx(4), yl), (cx(4), Y(3) - 0.33))

  // 说明
  content((-8.4, Y(5) - 1.5), anchor: "north-west", box(width: 15.4cm, align(left, {
    text(fill: accent)[执行单元在结果就绪前一个周期，把目的物理寄存器编号广播出来，所有表项的两个源标签都与它比较，相等就把对应的就绪位置 1。图中是 p38 的广播，使 mul p39,p38,p38 的两个就绪位都变成 1。]
    linebreak()
    [lw 需要 3 个周期，所以广播发生在选中之后的第 2 个周期结束时，使用者在第 3 个周期被选中。]
  })))
})
