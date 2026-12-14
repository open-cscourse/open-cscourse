// 第 3 步：四种等待方式的区别全在“等的时候在碰哪一块内存”。蓝色是等待者只读的地方，
// 红色是等待者反复写的地方，写会让别人的副本作废。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let row(y, name, tag, writes, own) = {
    let col = if writes { warn } else { accent }
    content((-0.15, y + 0.3), anchor: "east", small(name))
    unit(draw, (0, y), (2.0, y + 0.6), tiny[一个锁变量], bad: writes, new: not writes and not own)
    for i in range(3) {
      let bx = 3.8 + i * 1.85
      unit(draw, (bx, y), (bx + 1.4, y + 0.6), tiny[等待者 #(i + 1)], bg: white, w: 0.7pt)
      if own {
        unit(draw, (bx, y - 0.85), (bx + 1.4, y - 0.35), tiny[自己的槽位], new: true)
        line((bx + 0.7, y), (bx + 0.7, y - 0.35), stroke: 0.8pt + accent,
          mark: (start: ">", end: ">", fill: accent, scale: 0.5))
      } else {
        line((bx + 0.7, y), (bx + 0.7, y - 0.3), stroke: 0.7pt + col)
      }
    }
    if not own {
      line((4.5, y - 0.3), (8.2, y - 0.3), stroke: 0.7pt + col)
      line((4.5, y - 0.3), (2.05, y + 0.1), stroke: 0.9pt + col, mark: arrow(col))
    }
    content((9.6, y + 0.3), anchor: "west", box(width: 2.6cm, tiny(tag)))
  }
  row(4.6, [测试并设置], [每次重试都写，三个等待者互相作废], true, false)
  row(3.3, [先测试\ 再测试并设置], [只读，读到空闲才写一次], false, false)
  row(2.0, [加退避], [抢不到就歇得更久，连读都少了], false, false)
  row(0.5, [排队锁], [各自旋在自己的位置上，解锁只叫醒下一个], false, true)
  content((-1.4, -0.85), anchor: "north-west", note(11.5)[
    前三种的等待者都盯着同一个地方，锁一放开就全体扑上去；排队锁把等待者排成一列，
    解锁时只动下一个人的那一格。])
})
