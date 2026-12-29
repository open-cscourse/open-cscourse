// 7.3.1 两两手工适配算子库对比共享多层中间表示编译漏斗
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：两两手工适配
  rect((0, 0), (8.4, 7.6), radius: 0.18, fill: grey_f, stroke: 0.85pt + orange_s)
  content((4.2, 7.1), anchor: "center", text(fill: orange_s, weight: "bold")[两两手工算子库直连（$M times N$ 条路径）])

  let fe_left = (
    (0.4, [PyTorch\ 算子集]),
    (3.0, [JAX\ 追踪图]),
    (5.6, [新兴复合\ 子图]),
  )
  let hw_left = (
    (0.4, [GPU\ 算子库]),
    (3.0, [TPU\ 算子库]),
    (5.6, [NPU\ 算子库]),
  )

  for (x, lbl) in fe_left {
    box_node(draw, (x, 5.2), (x + 2.4, 6.5), small(lbl), fill_c: white, stroke_c: grey_s)
  }
  for (x, lbl) in hw_left {
    box_node(draw, (x, 1.8), (x + 2.4, 3.1), small(lbl), fill_c: white, stroke_c: grey_s)
  }
  for (xf, _) in fe_left {
    for (xh, _) in hw_left {
      line((xf + 1.2, 5.2), (xh + 1.2, 3.1), stroke: 0.65pt + orange_s, mark: arrow(orange_s))
    }
  }
  box_node(draw, (0.4, 0.35), (8.0, 1.4),
    small(text(fill: orange_s)[未收录子图退回逐算子启动，反复读写片外 HBM]),
    fill_c: orange_f, stroke_c: orange_s)

  // 右面板：共享多层 IR 漏斗
  rect((9.2, 0), (17.6, 7.6), radius: 0.18, fill: grey_f, stroke: 0.85pt + blue_s)
  content((13.4, 7.1), anchor: "center", text(fill: blue_s, weight: "bold")[共享多层 IR 编译漏斗（$M + N$ 解耦）])

  let fe_right = (
    (9.6, [PyTorch\ 图捕获]),
    (12.2, [JAX\ 追踪图]),
    (14.8, [新兴复合\ 子图]),
  )
  let hw_right = (
    (9.6, [GPU\ 张量核码]),
    (12.2, [TPU\ 脉动指令]),
    (14.8, [NPU\ 立方体码]),
  )

  for (x, lbl) in fe_right {
    box_node(draw, (x, 5.4), (x + 2.4, 6.55), small(lbl), fill_c: white, stroke_c: grey_s)
    line((x + 1.2, 5.4), (13.4, 4.65), stroke: 0.8pt + blue_s, mark: arrow(blue_s))
  }

  box_node(draw, (9.8, 3.2), (17.0, 4.65),
    small(text(fill: blue_s, weight: "bold")[共享多层 IR 与跨算子融合编译遍]),
    fill_c: blue_f, stroke_c: blue_s, w: 1.0pt)

  for (x, lbl) in hw_right {
    line((13.4, 3.2), (x + 1.2, 2.5), stroke: 0.8pt + green_s, mark: arrow(green_s))
    box_node(draw, (x, 1.35), (x + 2.4, 2.5), small(lbl), fill_c: green_f, stroke_c: green_s)
  }

  box_node(draw, (9.6, 0.35), (17.2, 1.15),
    small(text(fill: green_s)[前后端解耦复用优化遍，中间激活驻留片上]),
    fill_c: green_f, stroke_c: green_s)
})
