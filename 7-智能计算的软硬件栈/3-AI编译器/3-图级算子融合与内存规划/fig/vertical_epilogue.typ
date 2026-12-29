// 7.3.3 未融合逐算子独立发射与纵向生产者消费者尾声融合对比
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *
  let pw = 8.3
  let gap = 0.8

  // (a) 左栏：未融合逐算子发射
  let x0 = 0.0
  rect((x0, 0.0), (x0 + pw, 8.35), radius: 0.18, fill: orange-bg, stroke: 0.85pt + orange-s)
  content((x0 + pw / 2, 7.86), anchor: "center", text(fill: orange-s, weight: "medium")[（a）未融合逐算子独立发射])

  let ops = (
    (6.30, [`MatMul` 核函数], [读 A,B (64M) 写 Z0 (32M)]),
    (4.74, [`BiasAdd` 核函数], [读 Z0 (32M) 写 Z1 (32M)]),
    (3.18, [`GELU` 核函数], [读 Z1 (32M) 写 Z2 (32M)]),
    (1.62, [`ResidualAdd` 核函数], [读 Z2,R (64M) 写 Y (32M)]),
  )
  for (yb, t1, t2) in ops {
    box-node(draw, (x0 + 0.65, yb), (x0 + pw - 0.65, yb + 1.12),
      [#t1 \ #sm(t2)], fill-c: white, stroke-c: orange-s)
  }
  for ym in (6.30, 4.74, 3.18) {
    line((x0 + pw / 2, ym), (x0 + pw / 2, ym - 0.44), stroke: 0.9pt + orange-s, mark: arr(orange-s))
    content((x0 + pw / 2 + 0.25, ym - 0.22), anchor: "west", sm(text(fill: orange-s)[HBM 往返]))
  }
  box-node(draw, (x0 + 0.55, 0.30), (x0 + pw - 0.55, 1.24),
    text(fill: orange-s)[4 次启动，片外总流量约 320 MiB], fill-c: orange-f, stroke-c: orange-s)

  // (b) 右栏：纵向生产者消费者尾声融合
  let x1 = pw + gap
  rect((x1, 0.0), (x1 + pw, 8.35), radius: 0.18, fill: blue-bg, stroke: 0.85pt + blue-s)
  content((x1 + pw / 2, 7.86), anchor: "center", text(fill: blue-s, weight: "medium")[（b）纵向生产者消费者尾声融合])

  box-node(draw, (x1 + 0.65, 6.46), (x1 + pw - 0.65, 7.38),
    [片外读入 A, B, b 与 R (96M)], fill-c: grey-f, stroke-c: grey-s)
  line((x1 + pw / 2, 6.46), (x1 + pw / 2, 6.02), stroke: 0.9pt + blue-s, mark: arr(blue-s))

  rect((x1 + 0.55, 2.86), (x1 + pw - 0.55, 6.02), radius: 0.16, fill: blue-f,
    stroke: (paint: blue-s, thickness: 0.95pt, dash: "dashed"))
  content((x1 + pw / 2, 5.62), anchor: "center", sm(text(fill: blue-s)[单次融合核（片上寄存器与 SRAM）]))

  box-node(draw, (x1 + 0.95, 4.44), (x1 + pw - 0.95, 5.30),
    [`MatMul` 分块累加器 `acc`], fill-c: white, stroke-c: blue-s)
  line((x1 + pw / 2, 4.44), (x1 + pw / 2, 4.02), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  box-node(draw, (x1 + 0.95, 3.06), (x1 + pw - 0.95, 4.02),
    [写回尾声就地加偏置、激活与残差], fill-c: white, stroke-c: blue-s)

  line((x1 + pw / 2, 2.86), (x1 + pw / 2, 2.44), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  box-node(draw, (x1 + 0.65, 1.54), (x1 + pw - 0.65, 2.44),
    [片外仅写出一次结果 Y (32M)], fill-c: grey-f, stroke-c: grey-s)

  box-node(draw, (x1 + 0.55, 0.30), (x1 + pw - 0.55, 1.24),
    text(fill: blue-s)[1 次启动，总流量约 128 MiB（省 192 MiB）], fill-c: blue-f, stroke-c: blue-s)
})
