// 第 4 步：等一次锁要烧掉多少处理器时间。自旋烧掉的与临界区一样长，睡眠烧掉的
// 基本是一个常数，两条线在 4 微秒附近相交。数据由 ../code/m4.c 测得。
#import "common.typ": *
#show: base
#let spin = ((0.5, 1.21), (1, 1.24), (2, 2.25), (5, 5.24), (10, 10.24), (50, 50.63), (200, 200.75))
#let sleep = ((0.5, 1.21), (1, 1.56), (2, 3.99), (5, 4.07), (10, 4.26), (50, 4.69), (200, 10.26))
#canvas(length: 1cm, {
  import draw: *
  let X(v) = (calc.log(v, base: 10) + 0.5) * 1.55
  let Y(v) = (calc.log(v, base: 10) + 0.1) * 1.3
  // 坐标轴
  for v in (1, 10, 100) {
    line((0, Y(v)), (X(300.0), Y(v)), stroke: 0.3pt + luma(225))
    content((-0.12, Y(v)), anchor: "east", tiny[#v])
  }
  for v in (0.5, 1, 2, 5, 10, 50, 200) {
    line((X(v * 1.0), 0), (X(v * 1.0), -0.1), stroke: 0.6pt + ink)
    content((X(v * 1.0), -0.18), anchor: "north", tiny[#v])
  }
  line((0, 0), (X(300.0), 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(300.0)), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(10.0), -0.42), anchor: "north", small[临界区长度（微秒，对数坐标）])
  content((-0.45, Y(300.0)), anchor: "south-west", small[等待期间烧掉的处理器时间（微秒，对数坐标）])
  // 两条曲线
  line(..spin.map(p => (X(p.at(0) * 1.0), Y(p.at(1)))), stroke: 1.3pt + warn)
  line(..sleep.map(p => (X(p.at(0) * 1.0), Y(p.at(1)))), stroke: 1.3pt + accent)
  for p in spin { circle((X(p.at(0) * 1.0), Y(p.at(1))), radius: 0.07, fill: warn, stroke: none) }
  for p in sleep { circle((X(p.at(0) * 1.0), Y(p.at(1))), radius: 0.07, fill: accent, stroke: none) }
  content((X(200.0) + 0.12, Y(200.0)), anchor: "west", text(size: 6.5pt, fill: warn)[自旋：等多久就烧多久])
  content((X(200.0) + 0.12, Y(10.3)), anchor: "west", box(width: 2.9cm, text(size: 6.5pt, fill: accent)[睡眠：只烧一次睡下再醒来的钱]))
  // 交叉点
  line((X(4.0), 0), (X(4.0), Y(300.0)), stroke: (paint: luma(120), thickness: 0.7pt, dash: "dashed"))
  content((X(4.0), Y(150.0)), anchor: "south", tiny[4 微秒])
  content((0, -0.95), anchor: "north-west", note(11.0)[
    两条线相交的那 4 微秒，正是本机睡一次再被叫醒要花掉的处理器时间。墙上时间则是另一本账：
    临界区 50 微秒时自旋等 50.8 微秒、睡眠等 58.4 微秒，自旋始终更快，
    差别在于睡下的那条线程把处理器让了出来。])
})
