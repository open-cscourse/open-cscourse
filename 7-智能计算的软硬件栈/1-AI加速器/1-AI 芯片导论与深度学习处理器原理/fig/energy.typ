// 一次运算与一次访存的能耗，横轴是对数坐标。数据取自 Horowitz 在 ISSCC 2014 上给出的
// 45 nm 工艺下的估计，访存一项都按读出一个 32 位字计算。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let X(pj) = (calc.log(pj) + 2) * 1.55          // 0.01 pJ 处为原点
  let rows = (
    ([8 位整数乘加], 0.23, false),
    ([32 位浮点乘加], 4.6, false),
    ([从 8 KiB 片上 SRAM 读一个字], 10.0, false),
    ([从 1 MiB 片上 SRAM 读一个字], 100.0, true),
    ([从片外 DRAM 读一个字], 1300.0, true),
  )
  for (r, (name, pj, hot)) in rows.enumerate() {
    let y = -r * 0.78
    content((-0.25, y + 0.26), anchor: "east", small(name))
    rect((0, y), (X(pj), y + 0.52),
      fill: if hot { accent } else { accent.lighten(55%) }, stroke: 0.5pt + accent.darken(10%))
    content((X(pj) + 0.18, y + 0.26), anchor: "west", small[#pj pJ])
  }
  // 横轴
  line((0, -3.5), (X(4000), -3.5), stroke: 0.8pt + ink, mark: arrow(ink))
  for pj in (0.01, 0.1, 1, 10, 100, 1000) {
    line((X(pj), -3.5), (X(pj), -3.62), stroke: 0.8pt + ink)
    content((X(pj), -3.75), small[#pj], anchor: "north")
  }
  content((X(3), -4.15), small[一次操作的能耗（pJ，对数坐标）], anchor: "north")
  content((X(1300), 0.95), anchor: "east",
    text(size: 6.5pt, fill: accent)[从片外读一个数的能耗，是做一次 8 位乘加的约五千倍])
})
