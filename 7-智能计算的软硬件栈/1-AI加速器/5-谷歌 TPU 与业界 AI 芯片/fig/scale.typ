// 把一块芯片的边界往外推的两条路：整片晶圆不切割，或者把一机架的芯片用高速互连
// 连成一个可以当作一台机器来编程的单位。两条路各自要回答的问题写在下面。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 一块芯片
  content((1.1, 3.6), anchor: "north", small[一块芯片])
  unit(draw, (0.3, 1.5), (1.9, 2.8), [裸片])
  content((1.1, 1.2), anchor: "north", text(size: 6pt)[几百平方毫米\ 几十 MiB 片上存储])
  // 晶圆级
  content((5.0, 3.6), anchor: "north", small[晶圆级集成])
  circle((5.0, 2.15), radius: 1.0, stroke: 0.9pt + ink, fill: white)
  for r in range(-3, 4) {
    for c in range(-3, 4) {
      let x = 5.0 + c * 0.28
      let y = 2.15 + r * 0.28
      if calc.sqrt(calc.pow(x - 5.0, 2) + calc.pow(y - 2.15, 2)) < 0.92 {
        rect((x - 0.12, y - 0.12), (x + 0.12, y + 0.12),
          fill: accent.lighten(80%), stroke: 0.3pt + accent)
      }
    }
  }
  content((5.0, 1.0), anchor: "north", text(size: 6pt)[
    整片晶圆不切割，层与层之间的\ 数据不出芯片；缺陷单元靠冗余绕开])
  // 机架级
  content((9.6, 3.6), anchor: "north", small[机架级超节点])
  rect((8.5, 1.15), (10.7, 2.85), stroke: 0.9pt + ink, fill: white)
  for r in range(5) {
    rect((8.65, 1.3 + r * 0.3), (10.55, 1.3 + r * 0.3 + 0.22),
      fill: if r == 4 { accent.lighten(55%) } else { accent.lighten(85%) }, stroke: 0.3pt + accent)
  }
  content((9.6, 2.6), text(size: 5.5pt)[交换机])
  content((9.6, 1.0), anchor: "north", text(size: 6pt)[
    一机架几十块芯片用铜缆全互连，\ 机架内的距离短到还用得起铜])
  content((0.0, 0.35), anchor: "north-west", small[
    两条路推的是同一个量，即单位时间里能送到运算单元跟前的字节数。])
})
