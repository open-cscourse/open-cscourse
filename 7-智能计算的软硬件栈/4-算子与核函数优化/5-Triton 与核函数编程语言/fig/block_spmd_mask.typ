// 线程级 SIMT 与块级 SPMD 编程粒度及尾块掩码保护对照图
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：线程级 SIMT
  rect((0, 0.2), (7.4, 6.6), radius: 0.16, fill: grey-f, stroke: 0.8pt + grey-s)
  content((3.7, 6.05), anchor: "center", text(weight: "bold", fill: ink)[线程级 SIMT 模型（CUDA C++）])

  for i in range(4) {
    let x0 = 0.45 + i * 1.68
    card(draw, (x0, 4.15), (x0 + 1.45, 5.35), [线程 #i \ `x[`#i`]`], fill: orange-f, stroke-c: orange-s)
  }

  card(
    draw,
    (0.45, 2.15),
    (6.95, 3.65),
    [手工换算 `blockIdx` 与 `threadIdx` \ 显式管理共享内存排布与存储体冲突],
    fill: white,
    stroke-c: orange-s,
  )

  card(
    draw,
    (0.45, 0.55),
    (6.95, 1.75),
    [手工插入线程屏障与矩阵寄存器片段],
    fill: orange-f,
    stroke-c: orange-s,
  )

  line((3.7, 4.15), (3.7, 3.65), stroke: 0.8pt + orange-s, mark: arrow-mark(orange-s))
  line((3.7, 2.15), (3.7, 1.75), stroke: 0.8pt + orange-s, mark: arrow-mark(orange-s))

  // 右侧：块级 SPMD
  let rx = 8.1
  rect((rx, 0.2), (17.2, 6.6), radius: 0.16, fill: grey-f, stroke: 0.8pt + blue-s)
  content((rx + 4.55, 6.05), anchor: "center", text(weight: "bold", fill: blue-s)[块级 SPMD 模型（Triton，总长 1000，块长 256）])

  let labels = ("0..255", "256..511", "512..767", "768..1023")
  for i in range(4) {
    let x0 = rx + 0.40 + i * 2.12
    let is-tail = i == 3
    card(
      draw,
      (x0, 4.15),
      (x0 + 1.94, 5.35),
      [`pid=`#i \ #small(labels.at(i))],
      fill: if is-tail { orange-f } else { blue-f },
      stroke-c: if is-tail { orange-s } else { blue-s },
    )
  }

  // 尾块展开
  line((rx + 7.73, 4.15), (rx + 6.3, 3.65), stroke: 0.8pt + orange-s, mark: arrow-mark(orange-s))

  card(
    draw,
    (rx + 0.40, 2.15),
    (rx + 5.75, 3.65),
    [合法区间 768..999（232 项） \ `mask = True` 正常读写],
    fill: green-f,
    stroke-c: green-s,
  )
  card(
    draw,
    (rx + 5.95, 2.15),
    (rx + 8.70, 3.65),
    [越界 24 项 \ `mask = False`],
    fill: orange-f,
    stroke-c: orange-s,
  )

  card(
    draw,
    (rx + 0.40, 0.55),
    (rx + 8.70, 1.75),
    [编译器自动推导线程映射、片上暂存与屏障],
    fill: blue-f,
    stroke-c: blue-s,
  )
})
