// 智能体核函数自动生成的独占隔离测评沙箱、反作弊核验与反馈进化闭环
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  card(
    draw,
    (0.0, 2.65),
    (3.7, 5.05),
    [#text(weight: "bold")[1\. 知识库检索] \ #small[硬件片上容量规格 \ 与高性能算子模板]],
    fill: grey-f,
    stroke-c: grey-s,
  )

  card(
    draw,
    (4.3, 2.65),
    (8.0, 5.05),
    [#text(weight: "bold", fill: blue-s)[2\. 候选代码合成] \ #small[生成或进化改写 \ 分块融合核函数]],
    fill: blue-f,
    stroke-c: blue-s,
  )

  card(
    draw,
    (8.6, 2.65),
    (12.6, 5.05),
    [#text(weight: "bold", fill: orange-s)[3\. 独占隔离测评] \ #small[子进程沙箱防崩溃 \ 单卡租约稳态计时]],
    fill: orange-f,
    stroke-c: orange-s,
  )

  card(
    draw,
    (13.2, 2.65),
    (17.2, 5.05),
    [#text(weight: "bold", fill: green-s)[4\. 反作弊与核验] \ #small[语法树拦截违规调库 \ 随机地址与边角形状]],
    fill: green-f,
    stroke-c: green-s,
  )

  line((3.7, 3.85), (4.3, 3.85), stroke: 0.9pt + grey-s, mark: arrow-mark(grey-s))
  line((8.0, 3.85), (8.6, 3.85), stroke: 0.9pt + blue-s, mark: arrow-mark(blue-s))
  line((12.6, 3.85), (13.2, 3.85), stroke: 0.9pt + orange-s, mark: arrow-mark(orange-s))

  // 达标入库分支
  card(
    draw,
    (13.2, 0.55),
    (17.2, 1.75),
    [达标 `fast_p` 拆解入库],
    fill: green-f,
    stroke-c: green-s,
  )
  line((15.2, 2.65), (15.2, 1.75), stroke: 0.9pt + green-s, mark: arrow-mark(green-s))

  // 进化反馈闭环
  line(
    (10.6, 2.65),
    (10.6, 1.15),
    (6.15, 1.15),
    (6.15, 2.65),
    stroke: (paint: orange-s, thickness: 0.9pt, dash: "dashed"),
    mark: arrow-mark(orange-s),
  )
  content(
    (8.25, 0.55),
    anchor: "center",
    small(text(fill: orange-s)[回传编译超限报错、首超差坐标与带宽寄存器剖析瓶颈]),
  )
})
