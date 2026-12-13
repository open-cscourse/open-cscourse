// 第 5 步：本机实测的 nice 值差与处理器份额之比。圆点是实测值，灰线是 1.25 的幂次，
// 两者在十级之差上仍然吻合。数据由 ../code/lin.c 的 nice 模式在本机测得。
#import "common.typ": *
#show: base
#let ds = (1, 2, 3, 5, 10)
#let got = (1.238, 1.563, 1.935, 3.031, 9.133)
#canvas(length: 1cm, {
  import draw: *
  let px(d) = 0.7 + d * 0.42
  let py(v) = 0.4 + calc.log(v) / calc.log(10.0) * 2.6
  line((0.7, 0.4), (5.3, 0.4), stroke: 0.7pt + ink)
  line((0.7, 0.4), (0.7, 3.2), stroke: 0.7pt + ink)
  for d in (0, 2, 4, 6, 8, 10) { content((px(d), 0.25), anchor: "north", small(str(d))) }
  for v in (1, 2, 5, 10) { content((0.6, py(v)), anchor: "east", small(str(v))) }
  content((3.0, -0.02), anchor: "north", small[两个任务的 nice 值之差])
  content((0.55, 3.35), anchor: "west", small[份额之比（对数刻度）])
  // 1.25 的幂次
  let prev = (px(0), py(1.0))
  for d in range(1, 11) {
    let v = calc.pow(1.25, d)
    line(prev, (px(d), py(v)), stroke: (paint: luma(130), thickness: 1pt, dash: "dashed"))
    prev = (px(d), py(v))
  }
  content((px(10), py(calc.pow(1.25, 10)) + 0.1), anchor: "south-east", small[$1.25^n$])
  for i in range(ds.len()) {
    circle((px(ds.at(i)), py(got.at(i))), radius: 0.075, fill: accent, stroke: none)
  }
  content((px(10) - 0.1, py(9.133) - 0.12), anchor: "north-east", small(text(fill: accent, [实测 9.13])))
})
