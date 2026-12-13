// 第 1 步：同一条任务流上装入单位越细，外部碎片越小。数字由 ../code/m1.c 测得。
#import "common.typ": *
#show: base
#let W = 6.4
#let rows = (("整块装入", 0.786, 1566, grey, ink), ("分成四段装入", 0.833, 1353, soft.lighten(70%), soft),
  ("切成 4 KiB 的定长页", 0.937, 0, accent.lighten(80%), accent))
#canvas(length: 1cm, {
  import draw: *
  // 三种装入单位的示意
  let pat(y, kind) = {
    if kind == 0 {
      for (x, w) in ((0.0, 1.35), (1.75, 2.0), (4.2, 1.1), (5.55, 1.15)) {
        rect((x, y), (x + w, y + 0.4), stroke: 0.6pt + ink, fill: grey)
      }
    } else if kind == 1 {
      let x = 0.0
      for w in (0.6, 0.2, 0.3, 0.5, 0.45, 0.7, 0.25, 0.35, 0.55, 0.3, 0.4, 0.6, 0.5, 0.45) {
        rect((x, y), (x + w, y + 0.4), stroke: 0.6pt + soft, fill: soft.lighten(70%))
        x = x + w + 0.08
      }
    } else {
      for i in range(0, 32) {
        let x = i * 0.21
        rect((x, y), (x + 0.18, y + 0.4), stroke: 0.5pt + accent, fill: accent.lighten(80%))
      }
    }
  }
  for (i, (name, util, starve, fill, col)) in rows.enumerate() {
    let y = -i * 1.3
    content((-0.15, y + 0.2), anchor: "east", small[#name])
    pat(y, i)
    rect((0, y - 0.62), (util * W, y - 0.22), stroke: 0.7pt + col, fill: fill)
    content((util * W + 0.12, y - 0.42), anchor: "west",
      tiny[利用率 #{calc.round(util * 1000) / 10} %，碎片卡住 #starve 次])
  }
  content((-2.6, -3.6), anchor: "north-west", small[上面一排是装入的单位，下面一条是平均利用率。])
})
