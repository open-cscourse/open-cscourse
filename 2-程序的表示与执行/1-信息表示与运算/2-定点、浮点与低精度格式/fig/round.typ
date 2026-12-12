// 四个舍入方向把同一个精确结果送到哪里去，以及它们对一次长累加的影响。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let a = 1.2
  let mid = 4.0
  let b = 6.8
  content((0, 4.75), anchor: "west",
    small[一个为正的精确结果落在相邻两个可表示值之间，标准要求先算得无穷精确再按当前方向舍入一次])
  line((a - 0.5, 4.2), (b + 0.5, 4.2), mark: arrow(ink), stroke: 0.7pt + ink)
  for (x, lab, sub) in ((a, "下邻", "尾数末位 0"), (b, "上邻", "尾数末位 1")) {
    line((x, 4.08), (x, 4.32), stroke: 1pt + accent)
    content((x, 4.42), anchor: "south", small(text(fill: accent, lab)))
    content((x, 4.02), anchor: "north", small(sub))
  }
  line((mid, 4.1), (mid, 4.3), stroke: (dash: "dashed", paint: warn))
  content((mid, 4.42), anchor: "south", small(text(fill: warn)[正中点]))

  // 四个方向各把三种位置送到哪里
  let rows = (
    ("roundTiesToEven", "下邻", "下邻（末位取偶）", "上邻", true),
    ("roundTowardZero", "下邻", "下邻", "下邻", false),
    ("roundTowardPositive", "上邻", "上邻", "上邻", false),
    ("roundTowardNegative", "下邻", "下邻", "下邻", false),
  )
  let cx = (0.1, 3.0, 4.6, 7.2)
  let cw = (2.8, 1.5, 2.5, 1.5)
  let hdr = ("舍入方向", "偏左时", "正落在中点时", "偏右时")
  for k in range(0, 4) {
    content((cx.at(k) + cw.at(k) / 2, 3.45), align(center, small(hdr.at(k))))
  }
  for (r, row) in rows.enumerate() {
    let y = 3.0 - r * 0.42
    for k in range(0, 4) {
      let hot = (k == 2 and row.at(4))
      rect((cx.at(k), y), (cx.at(k) + cw.at(k), y + 0.38), radius: 0.04,
        stroke: 0.6pt + (if hot { accent } else { ink }),
        fill: if hot { accent.lighten(88%) } else { grey })
      let txt = if k == 0 { mono(row.at(0)) } else { small(row.at(k)) }
      content((cx.at(k) + cw.at(k) / 2, y + 0.19), align(center, txt))
    }
  }
  content((9.0, 3.0 + 0.19), anchor: "west", small[默认方向，正负误差大体抵消])
  content((9.0, 2.58 + 0.19), anchor: "west", small[也就是截断，误差一律偏向零])
  content((9.0, 2.16 + 0.19), anchor: "west", small[误差一律偏大])
  content((9.0, 1.74 + 0.19), anchor: "west", small[误差一律偏小])

  // 实测：同一个累加换四个方向
  content((0, 1.2), anchor: "west",
    small[把 #sym.space $1 slash 1$ 到 #sym.space $1 slash 10^7$ #sym.space 用单精度依次累加，只换舍入方向，双精度参考值是 16.695311])
  let got = (("向最近、平局取偶", "15.403683", false), ("向零", "14.017816", true),
             ("向正无穷", "31.107483", true), ("向负无穷", "14.017816", true))
  for (k, (name, v, bad)) in got.enumerate() {
    let x = 0.1 + k * 2.7
    rect((x, 0.35), (x + 2.5, 0.95), radius: 0.05,
      stroke: 0.6pt + (if bad { warn } else { accent }),
      fill: if bad { warn.lighten(90%) } else { accent.lighten(90%) })
    content((x + 1.25, 0.78), align(center, small(name)))
    content((x + 1.25, 0.53), align(center, mono(v)))
  }
})
