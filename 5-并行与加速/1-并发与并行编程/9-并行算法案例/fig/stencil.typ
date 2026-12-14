// 第 3 步：五点模板一轮的依赖。左边是一个格点要读的五个值，右边是一轮之内的并行
// 与轮与轮之间的依赖。数字由 ../code/s3.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：五点
  let cell(x, y, col) = rect((x, y), (x + 0.5, y + 0.5), radius: 0.04,
    stroke: 0.6pt + col, fill: col.lighten(85%))
  for (dx, dy) in ((0, 1), (-1, 0), (0, 0), (1, 0), (0, -1)) {
    cell(1.8 + dx * 0.6, 2.8 + dy * 0.6, if dx == 0 and dy == 0 { warn } else { accent })
  }
  content((2.05, 3.05), tiny(text(fill: warn)[c]))
  content((2.05, 3.65), tiny[n])
  content((2.05, 2.45), tiny[s])
  content((1.45, 3.05), tiny[w])
  content((2.65, 3.05), tiny[e])
  content((2.05, 4.1), anchor: "south", small[一个格点读五个值])
  content((2.05, 2.1), anchor: "north", box(width: 4.2cm, align(center, tiny[
    新值是这五个旧值的平均，全部取自上一轮，所以同一轮里谁先算都一样])))
  // 右：三轮
  let gx = 5.6
  for t in range(3) {
    let y = 3.4 - t * 1.0
    for k in range(7) {
      rect((gx + k * 0.42, y), (gx + k * 0.42 + 0.34, y + 0.34), radius: 0.03,
        stroke: 0.4pt + accent, fill: accent.lighten(85%))
    }
    content((gx - 0.15, y + 0.17), anchor: "east", tiny[第 #(t + 1) 轮])
    if t < 2 {
      for k in (1, 3, 5) {
        line((gx + k * 0.42 + 0.17, y), (gx + k * 0.42 + 0.17, y - 0.66),
          stroke: 0.7pt + warn, mark: arrow(warn))
      }
    }
  }
  content((gx + 1.5, 3.95), anchor: "south", small[轮内无依赖，轮间全是依赖])
  content((gx + 3.2, 2.6), anchor: "west", box(width: 5.3cm, tiny[
    一张 4096×4096 的网格两份共 128 MiB，每轮都要从内存里过一遍。
    朴素版一条线程 1.45 纳秒每格，两条线程 1.56 倍，加到四条线程不再变快：它卡在带宽上，
    而不是卡在算力上。轮与轮之间的那道同步，是这个计算全部的串行成分。]))
  content((0, 1.05), anchor: "north-west", box(width: 14cm, small[
    雅可比迭代把新值写进另一张网格，一轮之内任何两个格点都互不影响；
    高斯-赛德尔就地更新，同一轮里有依赖，要靠红黑着色拆成两遍才并行，见 5.1.7。]))
})
