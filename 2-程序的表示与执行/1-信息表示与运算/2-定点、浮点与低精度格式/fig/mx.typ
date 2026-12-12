// MX 块浮点：32 个窄元素共享一个只有阶码的缩放因子，范围由共享指数补回来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.9), anchor: "west",
    small[OCP MX v1.0 规定块长 32，共享缩放因子是 E8M0，也就是一个字节的阶码，值只能是 2 的幂])
  // 缩放平面与数据平面
  unit(draw, (0.0, 4.1), (1.75, 4.5), small[共享因子 #sym.space $X$], new: true)
  content((0.875, 4.05), anchor: "north", small[缩放平面，每块 1 字节])
  let ex = 2.3
  let ew = 0.32
  for i in range(0, 32) {
    rect((ex + i * ew, 4.1), (ex + (i + 1) * ew, 4.5), stroke: 0.5pt + ink, fill: grey)
  }
  for (i, lab) in ((0, $P_1$), (1, $P_2$), (30, $P_31$), (31, $P_32$)) {
    content((ex + (i + 0.5) * ew, 4.3), align(center, small(lab)))
  }
  content((ex + 16 * ew, 4.3), align(center, small[#sym.dots.h]))
  content((ex + 16 * ew, 4.05), anchor: "north", small[数据平面，每块 32 个元素])
  content((0, 3.35), anchor: "west",
    small[块里第 #sym.space $i$ #sym.space 个值是 #sym.space $X P_i$；等效位宽是元素位宽加 #sym.space $8 slash 32 = 0.25$ #sym.space 比特])

  // 第 0 块的量化过程，元素格式取 E2M1
  content((0, 2.85), anchor: "west",
    small[拿 #sym.space $1 slash 1$ 到 #sym.space $1 slash 32$ #sym.space 这一块做 MXFP4，元素格式 E2M1 能表示的最大 2 的幂是 #sym.space $2^2$])
  let steps = (
    [块内最大绝对值是 #sym.space $1.0 = 2^0$],
    [共享指数取 #sym.space $0 - 2 = -2$],
    [元素存 #sym.space $4 slash i$，舍入到 E2M1],
  )
  for (k, body) in steps.enumerate() {
    let x = 0.1 + k * 3.7
    rect((x, 2.0), (x + 3.4, 2.5), radius: 0.05, stroke: 0.6pt + accent, fill: accent.lighten(90%))
    content((x + 1.7, 2.25), align(center, small(body)))
    if k < 2 {
      line((x + 3.45, 2.25), (x + 3.65, 2.25), mark: arrow(accent), stroke: 0.6pt + accent)
    }
  }

  // 实测对照：单独用窄格式，与按块共享指数
  content((0, 1.55), anchor: "west",
    small[把 #sym.space $1 slash 1$ 到 #sym.space $1 slash 1024$ #sym.space 这 1024 个数分成 32 块各量化一次，结果与不分块时对照])
  let rows = (
    ("E4M3 逐个量化", "8.00 比特", "0.9980", "1 个", true),
    ("MXFP8（E4M3）", "8.25 比特", "0.1233", "0 个", false),
    ("E2M1 逐个量化", "4.00 比特", "0.5000", "1021 个", true),
    ("MXFP4（E2M1）", "4.25 比特", "0.8750", "17 个", false),
  )
  content((2.0, 1.15), anchor: "west", small[等效位宽])
  content((4.0, 1.15), anchor: "west", small[最大相对误差])
  content((6.4, 1.15), anchor: "west", small[被舍成零的个数])
  for (k, (name, bits, err, zero, bad)) in rows.enumerate() {
    let y = 0.7 - k * 0.38
    content((1.9, y), anchor: "east", small(name))
    for (j, x) in (2.0, 4.0, 6.4).enumerate() {
      content((x, y), anchor: "west",
        small(text(fill: if bad { warn } else { accent }, (bits, err, zero).at(j))))
    }
  }
  content((8.3, 0.33), anchor: "west",
    small[多花 0.25 比特，E4M3 的下溢完全消失；])
  content((8.3, -0.02), anchor: "west",
    small[4 位的尾巴还剩一点，因为第一块里])
  content((8.3, -0.37), anchor: "west",
    small[的数跨了 32 倍，一块之内仍嫌宽])
})
