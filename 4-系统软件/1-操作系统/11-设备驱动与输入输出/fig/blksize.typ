// 第 4 步：本机上一次实测的请求大小与吞吐。横轴是一条请求的字节数，纵轴是吞吐，
// 两轴都是对数刻度。虚线是这块盘的单条请求上限 256 KiB，由 /sys/block/sda/queue 报出。
#import "common.typ": *
#show: base
#let X(kb) = 1.2 + (calc.log(kb) / calc.log(2) - 2) * 1.35     // 4 KiB 画在原点
#let Y(mb) = 0.9 + calc.log(mb) * 1.5                          // 1 MiB/s 画在原点
#canvas(length: 1cm, {
  import draw: *
  let pts = ((4, 5.08), (16, 22.36), (64, 75.39), (256, 157.17))
  line((X(4) - 0.6, Y(0.5)), (X(256) + 0.9, Y(0.5)), stroke: 0.6pt + ink)
  line((X(4) - 0.6, Y(0.5)), (X(4) - 0.6, Y(300)), stroke: 0.6pt + ink)
  for (kb, _) in pts { content((X(kb), Y(0.5) - 0.22), small[#kb KiB]) }
  for m in (1, 10, 100) {
    line((X(4) - 0.7, Y(m)), (X(4) - 0.6, Y(m)), stroke: 0.6pt + ink)
    content((X(4) - 0.8, Y(m)), anchor: "east", small[#m])
  }
  content((X(4) - 0.8, Y(300)), anchor: "east", small[MiB/s])
  for i in range(pts.len() - 1) {
    line((X(pts.at(i).at(0)), Y(pts.at(i).at(1))), (X(pts.at(i + 1).at(0)), Y(pts.at(i + 1).at(1))),
      stroke: 1.1pt + accent)
  }
  for (kb, mb) in pts {
    circle((X(kb), Y(mb)), radius: 0.08, fill: accent, stroke: none)
    content((X(kb) + 0.12, Y(mb) + 0.2), anchor: "south-west", small(text(fill: accent)[#mb]))
  }
  circle((X(4), Y(0.80)), radius: 0.08, fill: warn, stroke: none)
  content((X(4) + 0.15, Y(0.80)), anchor: "west", small(text(fill: warn)[同样 4 KiB，随机读只有 0.80]))
  line((X(256), Y(0.5)), (X(256), Y(250)), stroke: (dash: "dashed", paint: luma(150)))
  content((X(256) + 0.1, Y(250)), anchor: "west", small[单条请求上限])
  content((X(4) - 1.1, Y(0.5) - 0.6), anchor: "north-west", small[
    把一条请求做大是最便宜的优化：从 4 KiB 到 256 KiB，同样的字节数少发三十多条请求，吞吐高三十倍。])
})
