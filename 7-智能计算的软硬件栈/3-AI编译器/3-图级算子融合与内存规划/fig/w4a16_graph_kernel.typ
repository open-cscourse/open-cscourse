// 7.3.3 过度融合寄存器溢出边界与低比特（W4A16）片上即时反量化图算融合
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *
  let w = 17.5

  // 上排：未融合独立反量化核函数与过度融合溢出陷阱
  rect((0.0, 4.75), (w, 8.65), radius: 0.18, fill: orange-bg, stroke: 0.85pt + orange-s)
  content((w / 2, 8.15), anchor: "center",
    text(fill: orange-s, weight: "medium")[（a）未融合独立反量化（每参数 4.5 B）及过度融合溢出风险])

  box-node(draw, (0.55, 5.95), (4.25, 7.55),
    [HBM 读 `INT4` \ #sm[0.5 B/参数]], fill-c: grey-f, stroke-c: grey-s)
  line((4.25, 6.75), (4.95, 6.75), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  box-node(draw, (4.95, 5.95), (8.95, 7.55),
    [独立反量化核 \ #sm[写出 2.0 B FP16]], fill-c: orange-f, stroke-c: orange-s)
  line((8.95, 6.75), (9.65, 6.75), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  box-node(draw, (9.65, 5.95), (13.35, 7.55),
    [`MatMul` 核 \ #sm[重读 2.0 B FP16]], fill-c: white, stroke-c: orange-s)
  box-node(draw, (13.85, 5.15), (17.05, 7.55),
    text(fill: red-s)[过度融合陷阱 \ #sm[寄存器超限溢出 \ 落回片外局部内存]],
    fill-c: red-f, stroke-c: red-s)
  content((6.95, 5.30), anchor: "center", sm(text(fill: orange-s)[全精度权重在 HBM 额外写读一轮]))

  // 下排：图算融合前奏即时反量化 + 累加器 + 尾声
  rect((0.0, 0.25), (w, 4.25), radius: 0.18, fill: blue-bg, stroke: 0.85pt + blue-s)
  content((w / 2, 3.75), anchor: "center",
    text(fill: blue-s, weight: "medium")[（b）图算融合核函数（前奏即时解包与尾声融合，每参数约 0.5 B）])

  box-node(draw, (0.55, 1.15), (4.05, 3.05),
    [HBM 流式读 \ #sm[`INT4` 与缩放量]], fill-c: grey-f, stroke-c: grey-s)
  line((4.05, 2.10), (4.70, 2.10), stroke: 0.9pt + blue-s, mark: arr(blue-s))

  rect((4.70, 0.65), (13.65, 3.30), radius: 0.15, fill: blue-f,
    stroke: (paint: blue-s, thickness: 0.95pt, dash: "dashed"))
  box-node(draw, (5.05, 1.15), (8.95, 2.85),
    [前奏寄存器解包 \ #sm[$tilde(w) = s dot (q - z)$]], fill-c: white, stroke-c: blue-s)
  line((8.95, 2.00), (9.55, 2.00), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  box-node(draw, (9.55, 1.15), (13.30, 2.85),
    [张量核心 `acc` \ #sm[衔接尾声后处理]], fill-c: white, stroke-c: blue-s)

  line((13.65, 2.10), (14.25, 2.10), stroke: 0.9pt + green-s, mark: arr(green-s))
  box-node(draw, (14.25, 1.15), (17.05, 3.05),
    [HBM 写出 Y \ #sm(text(fill: green-s)[FP16 权重不落地])], fill-c: green-f, stroke-c: green-s)
})
