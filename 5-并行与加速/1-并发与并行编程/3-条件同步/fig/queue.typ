// 第 0 步：容量为 8 的有界队列，两个等待条件各挂在一端。
// 蓝色是这一步新加的两处“等”，它们此刻靠空转实现。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 八个槽位，前三个装着元素
  for i in range(8) {
    let x = 2.9 + i * 0.62
    unit(draw, (x, 1.3), (x + 0.56, 1.95),
      if i < 3 { tiny[#(i + 1)] } else { [] },
      bg: if i < 3 { accent.lighten(78%) } else { white })
  }
  content((5.4, 2.1), anchor: "south", small[容量 8 的环形缓冲，此刻有 3 个元素])
  // 读写位置
  line((3.18, 1.05), (3.18, 1.28), stroke: 0.7pt + ink, mark: arrow(ink))
  content((3.18, 0.95), anchor: "north", tiny[head])
  line((5.04, 1.05), (5.04, 1.28), stroke: 0.7pt + ink, mark: arrow(ink))
  content((5.04, 0.95), anchor: "north", tiny[tail])
  // 生产者与消费者
  unit(draw, (0.0, 1.25), (1.5, 2.0), [生产者])
  unit(draw, (8.2, 1.25), (9.7, 2.0), [消费者])
  line((1.5, 1.62), (2.85, 1.62), stroke: 0.9pt + ink, mark: arrow(ink))
  line((7.84, 1.62), (8.16, 1.62), stroke: 0.9pt + ink, mark: arrow(ink))
  // 两个等待条件
  content((0.75, 1.15), anchor: "north", align(center, tiny(text(fill: accent)[
    满了就等\ `count == CAP`])))
  content((8.95, 1.15), anchor: "north", align(center, tiny(text(fill: accent)[
    空了就等\ `count == 0`])))
  content((0.0, 2.55), anchor: "west", small[
    一把互斥量保护 head、tail 和 count；本步的“等”就是放掉锁再查一次，一刻不停。])
})
