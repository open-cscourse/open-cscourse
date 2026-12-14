// 第 3 步之二：桶大小的两头为难。左边是本机实测的每步耗时随桶数的变化，右边是模型算出的
// 藏不住的那一部分，两个进程时最优桶数是 40，128 个进程时只剩 5。数据取自 ../code/d3.c。
#import "common.typ": *
#show: base
#let nb = (1, 3, 5, 10, 22, 64, 128)
#let m3 = (21.951, 20.230, 21.441, 20.812, 20.470, 20.121, 20.719)
#let m4 = (21.297, 20.110, 19.985, 19.205, 17.985, 17.142, 16.409)
#let mb = (1, 4, 16, 64, 256)
#let v2 = (3.845, 0.970, 0.279, 0.214, 0.629)
#let v128 = (7.930, 3.126, 5.353, 19.626, 78.059)
#canvas(length: 1cm, {
  import draw: *
  let w = 5.0
  let h = 3.6
  // 左图：实测
  let px(b) = calc.log(b, base: 2) / 7.0 * w
  let py(v) = (v - 14.0) / 9.0 * h
  line((0, 0), (w + 0.15, 0), stroke: 0.7pt + ink)
  line((0, 0), (0, h + 0.15), stroke: 0.7pt + ink)
  for b in (1, 4, 16, 64) { content((px(b), -0.12), anchor: "north", tiny[#b]) }
  content((px(128), -0.12), anchor: "north", tiny[128])
  for v in (14, 16, 18, 20, 22) { content((-0.1, py(v)), anchor: "east", tiny[#v]) }
  content((w / 2, -0.55), anchor: "north", small[桶数])
  content((-0.62, h / 2), anchor: "south", small[每步毫秒], angle: 90deg)
  for i in range(6) {
    line((px(nb.at(i)), py(m3.at(i))), (px(nb.at(i + 1)), py(m3.at(i + 1))), stroke: 1.1pt + warn)
    line((px(nb.at(i)), py(m4.at(i))), (px(nb.at(i + 1)), py(m4.at(i + 1))), stroke: 1.2pt + accent)
  }
  for i in range(7) {
    circle((px(nb.at(i)), py(m3.at(i))), radius: 0.05, fill: warn, stroke: none)
    circle((px(nb.at(i)), py(m4.at(i))), radius: 0.05, fill: accent, stroke: none)
  }
  line((0, py(14.12)), (w, py(14.12)), stroke: (paint: good, thickness: 0.8pt, dash: "dashed"))
  content((w - 0.05, py(14.12) + 0.08), anchor: "south-east", tiny(text(fill: good)[只算不通信 14.1]))
  content((px(1.05), py(22.6)), anchor: "west", tiny(text(fill: warn)[算完再发]))
  content((px(10), py(17.4)), anchor: "west", tiny(text(fill: accent)[边算边发]))
  content((w / 2, h + 0.35), anchor: "south", small[本机实测，两个进程])
  // 右图：模型
  let ox = w + 1.5
  let qx(b) = ox + calc.log(b, base: 2) / 8.0 * w
  let qy(v) = (calc.log(v, base: 2) + 2.0) / 9.0 * h + 0.25
  line((ox, 0.1), (ox + w + 0.15, 0.1), stroke: 0.7pt + ink)
  line((ox, 0.1), (ox, h + 0.15), stroke: 0.7pt + ink)
  for b in mb { content((qx(b), -0.02), anchor: "north", tiny[#b]) }
  for v in (0.25, 1, 4, 16, 64) { content((ox - 0.1, qy(v)), anchor: "east", tiny[#v]) }
  line((ox, 0.25), (ox + w, 0.25), stroke: (paint: luma(200), thickness: 0.4pt))
  content((ox + w / 2, -0.45), anchor: "north", small[桶数])
  content((ox - 0.72, h / 2), anchor: "south", small[藏不住的毫秒], angle: 90deg)
  for i in range(4) {
    line((qx(mb.at(i)), qy(v2.at(i))), (qx(mb.at(i + 1)), qy(v2.at(i + 1))), stroke: 1.1pt + accent)
    line((qx(mb.at(i)), qy(v128.at(i))), (qx(mb.at(i + 1)), qy(v128.at(i + 1))), stroke: 1.1pt + warn)
  }
  line((qx(1) + 0.2, h - 0.15), (qx(1) + 0.65, h - 0.15), stroke: 1.1pt + accent)
  content((qx(1) + 0.75, h - 0.15), anchor: "west", tiny[2 个进程，最优 40 桶])
  line((qx(1) + 0.2, h - 0.45), (qx(1) + 0.65, h - 0.45), stroke: 1.1pt + warn)
  content((qx(1) + 0.75, h - 0.45), anchor: "west", tiny[128 个进程，最优 5 桶])
  content((ox + w / 2, h + 0.35), anchor: "south", small[模型，$alpha$ 与带宽取自 8.1.2])
  content((-0.9, -0.85), anchor: "north-west", note(13.4cm)[桶太大，靠前的层算完时第一桶还没发出去，藏得就少；桶太小，每一桶都要付一遍 $2(N-1)alpha$ 的延迟。本机 $alpha$ 只有 1.2 微秒，所以实测的最优落在最细的那一端；进程数一多，延迟项就把最优桶数按 $sqrt(K beta \/ (N alpha))$ 往回拉。])
})
