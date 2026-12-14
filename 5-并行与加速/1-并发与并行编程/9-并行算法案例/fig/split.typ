// 第 2 步：同一个矩阵的两种划分。按行平均分（上）与按非零元平均分（下），
// 下面两组条是四条线程实测的忙时，数字由 ../code/s2.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 行长剖面：最前面的一小撮行很长，后面的行都很短
  let prof(y) = {
    rect((0.9, y), (1.05, y + 0.62), stroke: none, fill: accent.lighten(55%))
    rect((1.05, y), (7.3, y + 0.16), stroke: none, fill: accent.lighten(82%))
    rect((0.9, y), (7.3, y + 0.62), stroke: 0.5pt + ink)
  }
  prof(3.9)
  for k in range(1, 4) {
    line((0.9 + k * 1.6, 3.8), (0.9 + k * 1.6, 4.62), stroke: 1pt + warn)
  }
  content((0.8, 4.21), anchor: "east", small[按行分])
  content((7.5, 4.21), anchor: "west", tiny(text(fill: warn)[行数四等分，非零元数 3 : 1 : 1 : 1]))
  prof(2.8)
  for x in (0.96, 1.015, 2.6) {
    line((x, 2.7), (x, 3.52), stroke: 1pt + accent)
  }
  content((0.8, 3.11), anchor: "east", small[按非零元分])
  content((7.5, 3.11), anchor: "west", tiny(text(fill: accent)[
    在行起点数组上二分，前三条线程都落在那一小撮稠密行里]))
  // 两组忙时条
  let busy(x0, y, vals, col, lab) = {
    content((x0 + 1.7, y + 0.5), anchor: "south", small(lab))
    for (k, v) in vals.enumerate() {
      rect((x0, y - k * 0.32), (x0 + 3.4 * v, y - k * 0.32 + 0.24), radius: 0.03,
        stroke: 0.4pt + col, fill: col.lighten(85%))
    }
  }
  busy(1.3, 1.9, (1.0, 0.36, 0.36, 0.36), warn, [按行分：忙闲不均 2.76，加速比 1.22])
  busy(8.0, 1.9, (1.0, 0.95, 0.95, 0.93), accent, [按非零元分：忙闲不均 1.06，加速比 2.51])
  content((0, 0.75), anchor: "north-west", box(width: 14cm, small[
    这个矩阵的前 1/256 行每行有 4096 个非零元，其余每行 8 个，
    按行平均分之后第一条线程手里的活是平均的三倍，四条线程只拿到 1.22 倍。
    换成随机度数的矩阵，两种分法实测一样好：行数多到统计上均匀时，平均分行就等于平均分活。]))
})
