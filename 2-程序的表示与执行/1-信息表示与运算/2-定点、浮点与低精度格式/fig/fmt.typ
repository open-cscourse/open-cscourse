// 低精度格式的分法对照：阶码位宽决定范围，尾数位宽决定精度。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bx = 1.15
  let bu = 0.098        // 一个二进制位的宽度
  content((0, 5.35), anchor: "west",
    small[同样一串位怎么分成阶码和尾数，就是这些格式之间的全部差别])
  // 图例
  rect((1.15, 4.85), (1.35, 5.15), stroke: 0.8pt + ink, fill: grey)
  content((1.45, 5.0), anchor: "west", small[符号与阶码])
  rect((3.0, 4.85), (3.2, 5.15), stroke: 0.8pt + accent, fill: accent.lighten(88%))
  content((3.3, 5.0), anchor: "west", small[尾数])
  let cols = ((4.4, "阶码＋尾数"), (6.0, "最大值"), (7.7, "最小规格化数"),
              (9.6, [$[1,2)$ 内]), (11.0, "最大相对误差"))
  for (x, lab) in cols {
    content((x, 4.42), anchor: "west", small(lab))
  }
  let rows = (
    ("FP32", 8, 23, "3.40e38", "1.18e-38", "8388608", "0.0000", false),
    ("TF32", 8, 10, "3.40e38", "1.18e-38", "1024", "0.0005", false),
    ("BF16", 8, 7, "3.39e38", "1.18e-38", "128", "0.0039", false),
    ("FP16", 5, 10, "65504", "6.10e-05", "1024", "0.0005", false),
    ("E5M2", 5, 2, "57344", "6.10e-05", "4", "0.1108", false),
    ("E4M3", 4, 3, "448", "1.56e-02", "8", "0.9980", true),
    ("E2M1", 2, 1, "6", "1.0", "2", "0.5000", true),
  )
  for (k, r) in rows.enumerate() {
    let y = 3.95 - k * 0.52
    content((bx - 0.12, y + 0.2), anchor: "east", mono(r.at(0)))
    fields(draw, bx, y, (1 + r.at(1) + r.at(2)) * bu, 0.4,
      ((1 + r.at(1), ""), (r.at(2), "", true)), bits: false)
    content((4.4, y + 0.2), anchor: "west", small[#r.at(1) ＋ #r.at(2)])
    for (j, x) in (6.0, 7.7, 9.6).enumerate() {
      content((x, y + 0.2), anchor: "west", small(r.at(3 + j)))
    }
    content((11.0, y + 0.2), anchor: "west",
      small(text(fill: if r.at(7) { warn } else { ink }, r.at(6))))
    if r.at(7) {
      content((11.9, y + 0.2), anchor: "west", small(text(fill: warn)[有数被舍成零]))
    }
  }
  content((0, 0.0), anchor: "west",
    small[最后一列是把 #sym.space $1 slash 1$ 到 #sym.space $1 slash 1024$ #sym.space 这 1024 个数各舍入一次量出来的，E4M3 有 1 个、E2M1 有 1021 个被舍成零])
  content((0, -0.35), anchor: "west",
    small[TF32 只是矩阵指令内部的运算格式，寄存器与内存里仍然是 FP32；其余各行都是真的存储格式])
})
