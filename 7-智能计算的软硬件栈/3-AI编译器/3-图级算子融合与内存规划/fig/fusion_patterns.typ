// 7.3.3 逐算子执行、纵向生产者至消费者融合与横向共享输入并行融合对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 4.40
  let gap = 0.50
  // 总宽度 3 * 4.40 + 2 * 0.50 = 14.20 cm

  // --- 左栏 未融合逐算子发射 ---
  let x0 = 0.0
  rect((x0, 0.10), (x0 + pw, 6.30), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((x0 + pw / 2, 5.98), anchor: "center", small(text(fill: warn)[*（a）未融合逐算子独立发射*]))

  let ops_a = (
    (4.95, [`MatMul` 核函数], [读 A,B(64) 写 Z0(32)]),
    (3.75, [`BiasAdd` 核函数], [读 Z0(32) 写 Z1(32)]),
    (2.55, [`GELU` 核函数], [读 Z1(32) 写 Z2(32)]),
    (1.35, [`ResidualAdd` 核函数], [读 Z2,R(64) 写 Y(32)]),
  )
  for (yc, title, sub) in ops_a {
    unit(draw, (x0 + 0.26, yc), (x0 + pw - 0.26, yc + 0.78),
      align(center)[#small[*#title*] \ #tiny(sub)], bg: white, c: warn, w: 0.75pt)
  }
  for yc in (4.57, 3.37, 2.17) {
    line((x0 + pw / 2, yc + 0.38), (x0 + pw / 2, yc - 0.06), stroke: 0.8pt + warn, mark: arrow(warn))
    content((x0 + pw / 2 + 0.12, yc + 0.16), anchor: "west", tiny(text(fill: warn)[片外 HBM 往返]))
  }
  unit(draw, (x0 + 0.22, 0.24), (x0 + pw - 0.22, 1.06),
    align(center)[#tiny(text(fill: warn)[*4 次核函数启动开销* \ 片外显存总流量约 320 MiB])],
    bg: warn.lighten(88%), c: warn, w: 0.75pt)

  // --- 中栏 纵向生产者至消费者流水融合 ---
  let x1 = pw + gap
  rect((x1, 0.10), (x1 + pw, 6.30), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((x1 + pw / 2, 5.98), anchor: "center", small(text(fill: accent)[*（b）纵向生产者至消费者融合*]))

  unit(draw, (x1 + 0.22, 5.00), (x1 + pw - 0.22, 5.64),
    align(center)[#tiny[片外读入 A, B, 偏置与残差 R]], bg: white, c: ink, w: 0.7pt)
  line((x1 + pw / 2, 5.00), (x1 + pw / 2, 4.66), stroke: 0.8pt + accent, mark: arrow(accent))

  rect((x1 + 0.20, 2.04), (x1 + pw - 0.20, 4.64), radius: 0.10, fill: accent.lighten(86%), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  content((x1 + pw / 2, 4.36), anchor: "center", tiny(text(fill: accent)[*单次融合核（片上寄存器与缓存）*]))
  unit(draw, (x1 + 0.38, 3.44), (x1 + pw - 0.38, 4.08),
    align(center)[#tiny[*`MatMul` 分块累加器 `acc`*]], bg: white, c: accent, w: 0.75pt)
  line((x1 + pw / 2, 3.44), (x1 + pw / 2, 3.12), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (x1 + 0.38, 2.20), (x1 + pw - 0.38, 3.10),
    align(center)[#tiny[*写回尾声（Epilogue）* \ 片上加偏置、GELU 与残差]], bg: white, c: accent, w: 0.75pt)

  line((x1 + pw / 2, 2.04), (x1 + pw / 2, 1.72), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (x1 + 0.22, 1.15), (x1 + pw - 0.22, 1.70),
    align(center)[#tiny[片外仅写出一次最终结果 Y(32)]], bg: white, c: ink, w: 0.7pt)

  unit(draw, (x1 + 0.22, 0.24), (x1 + pw - 0.22, 1.06),
    align(center)[#tiny(text(fill: accent)[*1 次核函数启动，省去 192 MiB* \ 片外显存总流量降至约 128 MiB])],
    bg: accent.lighten(85%), c: accent, w: 0.75pt)

  // --- 右栏 横向共享输入并行融合 ---
  let x2 = 2 * (pw + gap)
  rect((x2, 0.10), (x2 + pw, 6.30), radius: 0.12, fill: okcol.lighten(95%), stroke: 0.8pt + okcol)
  content((x2 + pw / 2, 5.98), anchor: "center", small(text(fill: okcol)[*（c）横向共享输入并行融合*]))

  unit(draw, (x2 + 0.36, 5.00), (x2 + pw - 0.36, 5.64),
    align(center)[#tiny[*共享输入张量 X* \ 片外 HBM 仅读取一次]], bg: white, c: okcol, w: 0.75pt)
  line((x2 + pw / 2, 5.00), (x2 + pw / 2, 4.66), stroke: 0.8pt + okcol, mark: arrow(okcol))

  rect((x2 + 0.20, 2.04), (x2 + pw - 0.20, 4.64), radius: 0.10, fill: okcol.lighten(86%), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"))
  content((x2 + pw / 2, 4.34), anchor: "center", tiny(text(fill: okcol)[*合并后的宽矩阵乘或并行核*]))

  let bw_sub = 1.18
  let sub_x = (x2 + 0.32, x2 + 1.61, x2 + 2.90)
  let sub_t = ([`X@WQ`], [`X@WK`], [`X@WV`])
  for i in range(3) {
    unit(draw, (sub_x.at(i), 2.84), (sub_x.at(i) + bw_sub, 3.92),
      align(center)[#tiny[*#sub_t.at(i)* \ 复用 X]], bg: white, c: okcol, w: 0.75pt)
  }
  content((x2 + pw / 2, 2.40), anchor: "center", tiny[同轮启动并行产出三路投影])

  line((x2 + pw / 2, 2.04), (x2 + pw / 2, 1.72), stroke: 0.8pt + okcol, mark: arrow(okcol))
  unit(draw, (x2 + 0.22, 1.15), (x2 + pw - 0.22, 1.70),
    align(center)[#tiny[分别写出 Q, K, V 或拼接张量]], bg: white, c: ink, w: 0.7pt)

  unit(draw, (x2 + 0.22, 0.24), (x2 + pw - 0.22, 1.06),
    align(center)[#tiny(text(fill: okcol)[*3 次启动合并为 1 次启动* \ 消除共享输入 X 的重复显存读取])],
    bg: okcol.lighten(86%), c: okcol, w: 0.75pt)
})
