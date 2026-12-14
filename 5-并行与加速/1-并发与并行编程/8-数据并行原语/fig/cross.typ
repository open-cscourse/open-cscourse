// 第 2 步：两趟扫描相对串行扫描的加速比随规模的变化，数字由 ../code/m2.c 测得。
// 横轴等距排的是 2 的幂，纵轴 1.0 那条线就是“赢过串行”的分界。
#import "common.typ": *
#show: base
#let lab = ([1 千], [1.6 万], [6.5 万], [26 万], [52 万], [100 万], [210 万], [420 万], [840 万])
#let s2 = (0.01, 0.18, 0.43, 0.64, 0.72, 0.73, 0.78, 0.90, 1.48)
#let s4 = (0.01, 0.09, 0.30, 0.78, 1.02, 1.22, 1.40, 1.27, 1.52)
#canvas(length: 1cm, {
  import draw: *
  let x(i) = 1.3 + i * 1.35
  let y(v) = 0.9 + v * 2.0
  line((1.0, y(0)), (x(8) + 0.5, y(0)), stroke: 0.8pt + ink, mark: arrow(ink))
  line((1.0, y(0)), (1.0, y(1.72)), stroke: 0.8pt + ink, mark: arrow(ink))
  for v in (0, 0.5, 1.0, 1.5) {
    line((0.92, y(v)), (1.0, y(v)), stroke: 0.7pt + ink)
    content((0.86, y(v)), anchor: "east", tiny[#v])
  }
  content((0.8, y(1.72)), anchor: "south-east", small[加速比])
  line((1.0, y(1.0)), (x(8) + 0.4, y(1.0)), stroke: (dash: "dashed", paint: warn,
    thickness: 0.8pt))
  content((1.05, y(1.0) + 0.07), anchor: "south-west", tiny(text(fill: warn)[赢过串行的分界]))
  for i in range(8) {
    line((x(i), y(s2.at(i))), (x(i + 1), y(s2.at(i + 1))), stroke: 1.2pt + luma(130))
    line((x(i), y(s4.at(i))), (x(i + 1), y(s4.at(i + 1))), stroke: 1.3pt + accent)
  }
  for i in range(9) {
    circle((x(i), y(s2.at(i))), radius: 0.055, fill: luma(130), stroke: none)
    circle((x(i), y(s4.at(i))), radius: 0.055, fill: accent, stroke: none)
    content((x(i), y(0) - 0.12), anchor: "north", tiny(lab.at(i)))
  }
  content((x(4), y(1.02) + 0.14), anchor: "south", tiny(text(fill: accent)[1.02]))
  content((x(8), y(1.52) + 0.1), anchor: "south-east", tiny(text(fill: accent)[四条线程]))
  content((x(7), y(0.90) - 0.12), anchor: "north", tiny(text(fill: luma(110))[两条线程]))
  content((x(4), y(0) - 0.45), anchor: "north", small[序列长度 $n$])
  content((0.6, y(0) - 0.8), anchor: "north-west", box(width: 13.4cm, small[
    四条线程在五十万个元素上下越过 1，一百万处 1.22，八百四十万处 1.52；
    两条线程要等到八百四十万个元素、输入输出合计 64 MiB 超出三级缓存之后才反超到 1.48。
    左端由固定开销决定：两趟各开一次线程再汇合一次，两条线程共 104 微秒、四条 253 微秒，
    相当于七万个元素的串行扫描。]))
})
