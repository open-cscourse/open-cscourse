// 第 5 步：三种把用户级执行流映射到内核线程上的办法。圆圈是用户级执行流，
// 方框是内核线程，蓝色的那一层是内核看得见、能单独调度的东西。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let panel(x, title, uk, note) = {
    content((x + 1.5, 3.5), anchor: "south", small(title))
    // 用户级执行流
    for i in range(4) { circle((x + 0.45 + i * 0.7, 3.0), radius: 0.2, stroke: 0.8pt + ink, fill: grey) }
    // 内核线程
    for i in range(uk) {
      unit(draw, (x + 0.2 + i * (2.6 / uk), 1.4), (x + 0.2 + i * (2.6 / uk) + 0.5, 1.9),
        none, new: true)
    }
    // 连线
    for i in range(4) {
      let k = if uk == 1 { 0 } else if uk == 4 { i } else { calc.rem(i, uk) }
      line((x + 0.45 + i * 0.7, 2.8), (x + 0.45 + k * (2.6 / uk), 1.9),
        stroke: (paint: luma(150), thickness: 0.6pt))
    }
    content((x + 1.5, 1.2), anchor: "north", small(note))
  }
  panel(0.0, [多对一], 1, [切换与创建全在用户态，\ 最快；一次阻塞调用\ 停住全部，也用不上\ 第二个核])
  panel(3.6, [一对一], 4, [内核看得见每一条，\ 能并行也能各自阻塞；\ 创建与切换都要\ 进内核])
  panel(7.2, [多对多], 2, [两头的好处都想要，\ 代价是用户态调度器\ 与内核要互相通报，\ 复杂且难调])
  for x in (3.4, 7.0) { line((x, 0.4), (x, 3.6), stroke: (paint: luma(210), thickness: 0.5pt)) }
  content((-0.1, 3.0), anchor: "east", small[用户级])
  content((-0.1, 1.65), anchor: "east", small(text(fill: accent, [内核线程])))
})
