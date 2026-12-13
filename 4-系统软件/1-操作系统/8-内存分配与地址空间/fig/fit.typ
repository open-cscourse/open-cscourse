// 第 0 步：四种做法在同一条任务流上的利用率与代价，数字由 ../code/m0.c 测得。
#import "common.typ": *
#show: base
#let rows = (("首次适配", 0.786, 827, 1566, "0"), ("最佳适配", 0.805, 847, 1463, "0"),
  ("最坏适配", 0.763, 798, 1701, "0"), ("首次适配加紧凑化", 0.938, 989, 334, "245 MiB"))
#canvas(length: 1cm, {
  import draw: *
  let X(u) = u * 7.2
  for (i, (name, util, placed, ext, moved)) in rows.enumerate() {
    let y = -i * 0.72
    content((-0.15, y + 0.22), anchor: "east", small[#name])
    rect((0, y), (X(util), y + 0.44), stroke: 0.7pt + (if i == 3 { accent } else { ink }),
      fill: if i == 3 { accent.lighten(80%) } else { grey })
    content((X(util) + 0.12, y + 0.22), anchor: "west",
      tiny[#calc.round(util * 1000) / 10 %，装入 #placed 个，卡住 #ext 次，搬运 #moved])
  }
  for u in (0.0, 0.25, 0.5, 0.75, 1.0) {
    line((X(u), 0.5), (X(u), -2.6), stroke: 0.3pt + luma(220))
    content((X(u), 0.55), anchor: "south", tiny[#calc.round(u * 100) %])
  }
  content((-1.5, -3.0), anchor: "north-west", small[横条是两千个刻度里内存的平均利用率。])
})
