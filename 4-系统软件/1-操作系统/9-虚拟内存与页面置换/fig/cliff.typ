// 第 6 步：把一个进程关进 128 MiB 的控制组里，工作集越过这条线之后吞吐怎样崩塌。
// 数据由 ../code/v5.c 测得，纵轴是对数刻度。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ws = (32, 64, 96, 112, 128, 160, 256, 512)
  let kps = (15745.1, 15666.4, 12949.2, 11796.7, 91.9, 0.7, 0.2, 0.2)
  let maj = (0.1, 0.1, 0.1, 0.1, 6.0, 204.8, 533.3, 724.3)
  let H = 5.0
  let px(i) = 1.5 + i * 1.32
  let py(v) = 0.7 + (calc.log(v, base: 10) + 1) * H / 5.5
  line((1.1, 0.7), (11.4, 0.7), stroke: 0.8pt + ink)
  line((1.1, 0.7), (1.1, 0.7 + H + 0.3), stroke: 0.8pt + ink)
  for (v, lab) in ((0.1, [0.1]), (1, [1]), (10, [10]), (100, [100]), (1000, [1000]),
                   (10000, [10000])) {
    line((0.98, py(v)), (1.1, py(v)), stroke: 0.6pt + ink)
    content((0.88, py(v)), anchor: "east", tiny(lab))
  }
  for (i, w) in ws.enumerate() { content((px(i), 0.58), anchor: "north", tiny[#w]) }
  content((6.3, 0.12), anchor: "north", small[工作集大小（MiB）])
  content((0.12, 0.7 + H / 2), anchor: "center", angle: 90deg, small[每秒千次访问])
  // 控制组的内存上限
  line((px(4) - 0.66, 0.7), (px(4) - 0.66, 0.7 + H + 0.2),
    stroke: (paint: warn, thickness: 1pt, dash: "dashed"))
  content((px(4) - 0.56, 0.7 + H + 0.25), anchor: "south-west",
    tiny(text(fill: warn)[控制组的上限 128 MiB]))
  // 吞吐曲线
  for i in range(ws.len() - 1) {
    line((px(i), py(kps.at(i))), (px(i + 1), py(kps.at(i + 1))), stroke: 1.2pt + accent)
  }
  for i in range(ws.len()) {
    circle((px(i), py(kps.at(i))), radius: 0.08, fill: accent, stroke: none)
    let low = py(kps.at(i)) < 1.6                   // 贴着横轴的几个点把数字标在上方
    content((px(i), py(kps.at(i)) + (if low { 0.18 } else { -0.18 })),
      anchor: if low { "south" } else { "north" }, tiny(text(fill: ink)[#maj.at(i)]))
  }
  content((px(1), py(kps.at(1)) + 0.25), anchor: "south",
    tiny(text(fill: ink)[点下面的数是每一千次访问里的主缺页次数]))
})
