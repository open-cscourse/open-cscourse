// 第 5 步：六个读者、两个写者跑 0.3 秒，三种策略各自饿死谁。
// 左边是完成的次数（对数刻度），右边是最长的一次等待。数据取自 ../code/q6.c。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([读优先], 13052, 2, 0, 309),
    ([写优先], 310, 4406, 252, 87),
    ([按到达次序], 1597, 510, 12, 12),
  )
  let y0 = 3.0
  content((3.9, y0 + 0.95), anchor: "south", small[完成次数（对数刻度）])
  line((2.2, y0 + 0.7), (5.6, y0 + 0.7), stroke: 0.6pt + luma(150))
  for (i, t) in ((0, [1]), (1, [10]), (2, [100]), (3, [1000]), (4, [10000])) {
    let x = 2.2 + i * 0.8
    line((x, y0 + 0.64), (x, y0 + 0.7), stroke: 0.6pt + luma(150))
    content((x, y0 + 0.76), anchor: "south", tiny(t))
  }
  content((8.3, y0 + 0.95), anchor: "south", small[最长的一次等待（毫秒）])
  line((7.4, y0 + 0.7), (10.0, y0 + 0.7), stroke: 0.6pt + luma(150))
  for (i, t) in ((0, [0]), (1, [150]), (2, [300])) {
    let x = 7.4 + i * 1.2
    line((x, y0 + 0.64), (x, y0 + 0.7), stroke: 0.6pt + luma(150))
    content((x, y0 + 0.76), anchor: "south", tiny(t))
  }
  for (i, row) in rows.enumerate() {
    let (name, rd, wr, rw, ww) = row
    let y = y0 - i * 1.0
    content((2.05, y + 0.05), anchor: "east", small(name))
    bar(draw, 2.2, y + 0.2, calc.log(rd) * 0.8, 0.3, good, [读 #rd])
    bar(draw, 2.2, y - 0.2, calc.log(wr) * 0.8, 0.3, accent, [写 #wr])
    bar(draw, 7.4, y + 0.2, rw / 300 * 2.4, 0.3, if rw > 100 { warn } else { good },
      [#rw])
    bar(draw, 7.4, y - 0.2, ww / 300 * 2.4, 0.3, if ww > 100 { warn } else { accent },
      [#ww])
  }
  content((0.0, 0.50), anchor: "north-west", small[
    读优先时写者 0.3 秒里只挤进去 2 次，写优先时读者被压到写者的零头。\
    按到达次序排队的版本两边的最长等待都只剩 12 毫秒，代价是读的吞吐降到八分之一。])
})
