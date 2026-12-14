// 第 6 步：集中式屏障的那一把锁在线程多时成为瓶颈，树形屏障把汇合分散到各层。
// 蓝色是树形结构中的中间节点。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：集中式
  content((1.9, 3.5), anchor: "south", small[集中式屏障])
  unit(draw, (1.1, 2.5), (2.7, 3.1), tiny[一把锁 + 计数])
  for i in range(4) {
    let x = 0.2 + i * 1.0
    unit(draw, (x, 1.3), (x + 0.8, 1.8), text(size: 5.5pt)[T#i])
    line((x + 0.4, 1.85), (1.9, 2.45), stroke: 0.8pt + warn, mark: arrow(warn))
  }
  content((1.9, 1.0), anchor: "north", align(center, tiny(text(fill: warn)[
    每个人都要碰同一个计数器，\ 一致性流量随线程数线性增长])))
  // 右：树形
  content((7.4, 3.5), anchor: "south", small[树形屏障])
  unit(draw, (6.7, 2.75), (8.1, 3.35), tiny[根], new: true)
  for j in range(2) {
    let cx = 6.2 + j * 2.4
    unit(draw, (cx - 0.55, 1.9), (cx + 0.55, 2.4), tiny[汇合], new: true)
    line((cx, 2.45), (7.4 + (cx - 7.4) * 0.22, 2.7), stroke: 0.8pt + accent,
      mark: arrow(accent))
    for i in range(2) {
      let x = cx - 0.9 + i * 1.0
      unit(draw, (x, 1.0), (x + 0.8, 1.5), text(size: 5.5pt)[T#(j * 2 + i)])
      line((x + 0.4, 1.55), (cx, 1.85), stroke: 0.8pt + accent, mark: arrow(accent))
    }
  }
  content((7.4, 0.7), anchor: "north", align(center, tiny(text(fill: accent)[
    每个节点只有两个孩子来碰，\ 汇合的深度是 $log_2 P$])))
  content((0.0, -0.1), anchor: "north-west", small[
    本小节这个集中式屏障实测每轮 11.2、29.8、70.8 微秒，对应 2、4、8 条线程；\
    增长比线程数还快，因为八条线程只有四个逻辑处理器可用。])
})
