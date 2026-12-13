// 第 4 步：被切走一次之后，走完一圈工作集的平均访存时间。灰线是独占处理器时测得的，
// 蓝线是每走一圈就被对面挤占一次时测得的。数据由 ../code/t4.c 的 cache 模式测得。
#import "common.typ": *
#show: base
#let xs = (16, 32, 64, 128, 256, 1024, 4096)
#let alone = (2.29, 2.81, 5.73, 5.66, 5.69, 16.72, 97.39)
#let sw = (5.52, 5.69, 5.75, 5.73, 5.83, 25.67, 102.43)
#canvas(length: 1cm, {
  import draw: *
  let px(k) = 0.3 + (calc.log(k) / calc.log(2.0) - 4.0) * 0.95
  let py(v) = 0.35 + (calc.log(v) / calc.log(10.0)) * 1.55
  // 坐标轴
  line((0.3, 0.35), (8.0, 0.35), stroke: 0.7pt + ink)
  line((0.3, 0.35), (0.3, 3.6), stroke: 0.7pt + ink)
  for k in xs {
    content((px(k), 0.2), anchor: "north", small(if k >= 1024 { str(k / 1024) + "M" } else { str(k) + "K" }))
  }
  for v in (1, 2, 5, 10, 20, 50, 100) {
    content((0.2, py(v)), anchor: "east", small(str(v)))
    line((0.3, py(v)), (8.0, py(v)), stroke: (paint: luma(225), thickness: 0.4pt))
  }
  content((0.0, 3.75), anchor: "west", small[纳秒每次访问])
  content((4.2, -0.15), anchor: "north", small[每条执行流的工作集大小（字节）])
  // 一级、二级缓存的边界
  for (k, nm) in ((32, [一级 32K]), (256, [二级 256K])) {
    line((px(k), 0.35), (px(k), 3.5), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"))
    content((px(k) + 0.06, 3.5), anchor: "north-west", small(text(fill: warn, nm)))
  }
  // 两条曲线
  for i in range(xs.len() - 1) {
    line((px(xs.at(i)), py(alone.at(i))), (px(xs.at(i + 1)), py(alone.at(i + 1))),
      stroke: 1pt + ink)
    line((px(xs.at(i)), py(sw.at(i))), (px(xs.at(i + 1)), py(sw.at(i + 1))), stroke: 1.1pt + accent)
  }
  for i in range(xs.len()) {
    circle((px(xs.at(i)), py(alone.at(i))), radius: 0.07, fill: ink, stroke: none)
    circle((px(xs.at(i)), py(sw.at(i))), radius: 0.07, fill: accent, stroke: none)
  }
  content((px(45), py(2.3)), anchor: "north", small[独占处理器])
  content((px(45), py(7.6)), anchor: "south", small(text(fill: accent, [每圈被切走一次])))
})
