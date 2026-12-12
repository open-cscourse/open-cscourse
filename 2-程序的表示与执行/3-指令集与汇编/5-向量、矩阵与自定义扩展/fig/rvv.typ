// RISC-V 向量扩展的编程模型：vsetvli 的各个字段、掩码寄存器，以及三种向量访存寻址。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // ===== 上半：vsetvli 的字段 =====
  content((0, 6.1), anchor: "west", small[一条 `vsetvli` 把这一轮的形状一次说清楚])
  let toks = (("vsetvli", 1.35), ("t0,", 0.78), ("a0,", 0.78),
              ("e32,", 0.92), ("m2,", 0.78), ("ta,", 0.72), ("ma", 0.62))
  let xs = ()
  let x = 0.0
  for (t, w) in toks {
    rect((x, 5.3), (x + w, 5.84), radius: 0.06, stroke: 0.9pt + accent,
      fill: accent.lighten(90%))
    content((x + w / 2, 5.57), mono(t))
    xs.push(x + w / 2)
    x += w + 0.1
  }
  // 各个字段的含义，逐行列出，不用引线，免得连线彼此交叉
  let rows = (
    ("t0", [硬件把这一轮能做的元素个数写到这里]),
    ("a0", [程序告诉硬件还剩多少个元素要处理]),
    ("e32", [每个元素 32 位]),
    ("m2", [把 2 个向量寄存器并成一组用]),
    ("ta", [这一轮用不到的尾部元素允许被写成全 1]),
    ("ma", [被掩码挡住的元素也允许被写成全 1]),
  )
  for (i, (f, d)) in rows.enumerate() {
    let y = 4.85 - i * 0.42
    content((0.1, y), anchor: "west", text(fill: accent, mono(f)))
    content((1.15, y), anchor: "west", text(size: 6.5pt, d))
  }
  rect((7.3, 5.3), (14.3, 5.84), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
  content((10.8, 5.57), small[一轮最多做 $"VLEN" times "LMUL" \/ "SEW"$ 个元素，程序不必知道 VLEN])
  // ===== 下半左：掩码 =====
  content((0, 2.05), anchor: "west", small[掩码寄存器 v0 决定哪些分道参与运算])
  for i in range(8) {
    let m = (1, 0, 1, 1, 0, 1, 0, 1).at(i)
    rect((0.5 + i * 0.62, 1.3), (0.5 + i * 0.62 + 0.54, 1.84), radius: 0.05,
      stroke: 0.8pt + if m == 1 { accent } else { ink },
      fill: if m == 1 { accent.lighten(85%) } else { white })
    content((0.5 + i * 0.62 + 0.27, 1.57), text(size: 6pt)[#m])
    rect((0.5 + i * 0.62, 0.5), (0.5 + i * 0.62 + 0.54, 1.04), radius: 0.05,
      stroke: 0.8pt + ink, fill: if m == 1 { accent.lighten(85%) } else { grey })
    content((0.5 + i * 0.62 + 0.27, 0.77), text(size: 5.5pt, if m == 1 [更新] else [不动]))
  }
  content((0.4, 1.57), anchor: "east", mono("v0"))
  content((0.4, 0.77), anchor: "east", mono("v1"))
  // ===== 下半右：三种访存寻址 =====
  let x0 = 6.5
  content((x0, 2.05), anchor: "west", small[三种向量访存寻址读到的元素])
  let strip(y, picks, label) = {
    for i in range(12) {
      let on = picks.contains(i)
      rect((x0 + i * 0.3, y), (x0 + i * 0.3 + 0.26, y + 0.3), radius: 0.03,
        stroke: 0.6pt + if on { accent } else { luma(170) },
        fill: if on { accent.lighten(80%) } else { white })
    }
    content((x0 + 3.8, y + 0.15), anchor: "west", small(label))
  }
  strip(1.5, (0, 1, 2, 3, 4), [单位步长，读连续的元素])
  strip(0.9, (0, 2, 4, 6, 8), [固定步长，取出矩阵的一列])
  strip(0.3, (1, 4, 5, 9, 11), [索引寻址，地址由索引向量给出])
})
