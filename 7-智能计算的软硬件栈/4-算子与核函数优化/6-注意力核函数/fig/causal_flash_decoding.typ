// 因果掩码二维分块三区剪枝与 Flash-Decoding 沿键值序列维并行合并原理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 左侧 因果掩码二维分块网格（宽 6.75 cm）
  rect((0, 0.55), (6.75, 6.20), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.375, 5.86), anchor: "center", [*因果掩码（Causal Mask）分块三区剪枝*])

  let gx = 1.10
  let gy = 2.20
  let cell = 0.76
  for c in range(4) {
    content((gx + c * cell + cell / 2, gy + 4 * cell + 0.22), anchor: "center", tiny[`K`#str(c)])
  }
  for r in range(4) {
    let y_top = gy + (3 - r) * cell + cell
    let y_bot = gy + (3 - r) * cell
    content((gx - 0.35, (y_top + y_bot) / 2), anchor: "center", tiny[`Q`#str(r)])
    for c in range(4) {
      let x_l = gx + c * cell
      let x_r = x_l + cell
      if c < r {
        rect((x_l + 0.03, y_bot + 0.03), (x_r - 0.03, y_top - 0.03), radius: 0.06,
          fill: accent.lighten(86%), stroke: 0.75pt + accent)
        content(((x_l + x_r) / 2, (y_bot + y_top) / 2), anchor: "center", tiny[全算])
      } else if c == r {
        rect((x_l + 0.03, y_bot + 0.03), (x_r - 0.03, y_top - 0.03), radius: 0.06,
          fill: warn.lighten(88%), stroke: 0.75pt + warn)
        content(((x_l + x_r) / 2, (y_bot + y_top) / 2), anchor: "center", tiny[掩码])
      } else {
        rect((x_l + 0.03, y_bot + 0.03), (x_r - 0.03, y_top - 0.03), radius: 0.06,
          fill: white, stroke: (paint: ink.lighten(45%), thickness: 0.65pt, dash: "dashed"))
        content(((x_l + x_r) / 2, (y_bot + y_top) / 2), anchor: "center", tiny(text(fill: ink.lighten(35%))[跳过]))
      }
    }
  }

  unit(draw, (4.35, 4.25), (6.48, 5.20),
    tiny[*严格下三角*\ 免掩码全速乘加],
    new: true, w: 0.7pt)
  unit(draw, (4.35, 3.18), (6.48, 4.10),
    tiny[*主对角线块*\ 块内比较 `c<=r`],
    bg: warn.lighten(90%), c: warn, w: 0.7pt)
  unit(draw, (4.35, 2.20), (6.48, 3.03),
    tiny[*严格上三角*\ 整块跳过零访存],
    bg: white, c: ink.lighten(35%), w: 0.7pt)

  unit(draw, (0.28, 0.80), (6.48, 1.88),
    tiny[列块起点大于行块终点时直接跳过内循环\ 长序列下省去近半数键值读取与矩阵乘],
    bg: white, c: ink, w: 0.75pt)

  // 右侧 Flash-Decoding 键值切分并行归约（宽 6.95 cm）
  let dx = 7.15
  rect((dx, 0.55), (W, 6.20), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((dx + 3.475, 5.86), anchor: "center", text(fill: accent)[*Flash-Decoding 沿键值维并行合并*])

  unit(draw, (dx + 1.35, 4.78), (dx + 5.60, 5.45),
    tiny[*解码单查询向量* $q in RR^(1 times d)$（$N_q = 1$）],
    bg: white, c: accent, w: 0.8pt)

  let sw = 1.98
  let sgap = 0.22
  let sx0 = dx + 0.28
  let splits = (
    (0, [键值段 1], [$(O_1, m_1, ell_1)$]),
    (1, [键值段 2], [$(O_2, m_2, ell_2)$]),
    (2, [键值段 $S$], [$(O_S, m_S, ell_S)$]),
  )
  for (i, sname, out_t) in splits {
    let x = sx0 + i * (sw + sgap)
    line((dx + 3.475, 4.78), (x + sw / 2, 4.28), stroke: 0.75pt + accent, mark: arrow(accent))
    unit(draw, (x, 2.92), (x + sw, 4.28),
      tiny[*#sname*\ 独立线程块扫描\ 输出 #out_t],
      new: true, w: 0.8pt)
    line((x + sw / 2, 2.92), (dx + 3.475, 2.40), stroke: 0.75pt + accent, mark: arrow(accent))
  }

  unit(draw, (dx + 0.28, 0.80), (dx + 6.67, 2.40),
    tiny[*对数指数和（LSE）归约合并核函数*\ 算局部 $"lse"_k = m_k + ln ell_k$ 与全局 $"lse" = ln sum_k e^("lse"_k)$\ 按权重 $w_k = e^("lse"_k - "lse")$ 合并 $sum_k w_k O_k$\ 小批次解码也能跑满全卡流式多处理器],
    bg: white, c: accent, w: 0.8pt)

  content((W / 2, 0.18), anchor: "center",
    small[预填充借因果下三角整块剪枝；解码沿长键值轴切分并行并借在线统计量可结合性精确合并])
})
