// 定点数：小数点的位置写在约定里，它一刀切地决定了分辨率与范围。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.9
  let bw = 6.4          // 位域条的总宽度，代表 32 个二进制位
  let rows = (
    (30, "Q1.30", "9.31e-10", "2", $plus.minus 2$),
    (24, "Q7.24", "5.96e-08", "128", $plus.minus 128$),
    (16, "Q15.16", "1.53e-05", "32768", $plus.minus 32768$),
  )
  content((0, 4.55), anchor: "west",
    small[同一个 32 位带符号整数 #sym.space $v$，约定它代表实数 #sym.space $v slash 2^f$])
  for (k, (f, name, res, max, rng)) in rows.enumerate() {
    let y = 3.7 - k * 0.78
    content((x0 - 0.15, y + 0.19), anchor: "east", mono(name))
    let iw = 31 - f
    fields(draw, x0, y, bw, 0.38, (
      (1, "符"),
      (iw, if iw > 4 { "整数 " + str(iw) + " 位" } else { "" }),
      (f, "小数 " + str(f) + " 位", true),
    ), bits: false)
    // 小数点的位置
    let px = x0 + bw * (1 + iw) / 32
    line((px, y - 0.1), (px, y + 0.48), stroke: 1pt + warn)
    content((px, y - 0.12), anchor: "north", small(text(fill: warn)[小数点]))
    content((x0 + bw + 0.3, y + 0.19), anchor: "west",
      small[整数 #iw 位，分辨率 #res，范围 #rng])
  }
  // 实测：同一个累加在三个位置下的结果
  content((0, 1.15), anchor: "west",
    small[累加 #sym.space $1 slash 1$ 到 #sym.space $1 slash 10^7$，双精度参考值是 16.695311])
  let got = (
    ("Q1.30", "加到第 4 项就溢出，累加器停在 2.000000", true),
    ("Q7.24", "两头都够，得 16.701685，一千万次量化误差攒出 0.0064", false),
    ("Q15.16", "有 9868929 项小于半个分辨率被舍成零，得 12.631027", true),
  )
  for (k, (name, note, bad)) in got.enumerate() {
    let y = 0.62 - k * 0.42
    rect((x0 - 1.6, y), (x0 + 7.6, y + 0.38), radius: 0.05,
      stroke: 0.6pt + (if bad { warn } else { accent }),
      fill: if bad { warn.lighten(90%) } else { accent.lighten(88%) })
    content((x0 - 1.45, y + 0.19), anchor: "west", mono(name))
    content((x0 - 0.25, y + 0.19), anchor: "west", small(note))
  }
})
