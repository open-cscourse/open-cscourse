// 多级软件流水线环形片上缓冲与单核 96 KiB 共享内存容量边界过滤
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：三级软件流水环形缓冲
  rect((0, 0.2), (7.8, 6.4), radius: 0.16, fill: grey-f, stroke: 0.8pt + blue-s)
  content((3.9, 5.9), anchor: "center", text(weight: "bold", fill: blue-s)[多级软件流水环形共享内存缓冲])

  card(
    draw,
    (0.40, 4.45),
    (7.40, 5.35),
    [片外显存异步预取第 $t+2$ 步分块],
    fill: white,
    stroke-c: grey-s,
  )

  for i in range(3) {
    let x0 = 0.55 + i * 2.30
    card(
      draw,
      (x0, 2.40),
      (x0 + 2.10, 3.70),
      [缓冲槽 #i \ #small(if i == 0 [消费 $t$] else if i == 1 [就绪 $t+1$] else [写入 $t+2$])],
      fill: if i == 0 { green-f } else { blue-f },
      stroke-c: if i == 0 { green-s } else { blue-s },
    )
  }

  card(
    draw,
    (0.40, 0.60),
    (7.40, 1.65),
    [矩阵单元并发执行第 $t$ 步乘加运算],
    fill: green-f,
    stroke-c: green-s,
  )

  line((6.20, 4.45), (6.20, 3.70), stroke: 0.9pt + blue-s, mark: arrow-mark(blue-s))
  line((1.60, 2.40), (1.60, 1.65), stroke: 0.9pt + green-s, mark: arrow-mark(green-s))

  // 右侧：单核 96 KiB 容量边界过滤
  let rx = 8.4
  rect((rx, 0.2), (17.2, 6.4), radius: 0.16, fill: grey-f, stroke: 0.8pt + grey-s)
  content((rx + 4.4, 5.9), anchor: "center", text(weight: "bold")[单核 96 KiB 共享内存容量硬边界过滤])

  // 候选 1：16 KiB
  card(
    draw,
    (rx + 0.45, 4.15),
    (rx + 3.45, 5.20),
    [`64x64x32` 二级 \ 占 16 KiB（偏小）],
    fill: white,
    stroke-c: grey-s,
  )

  // 候选 2：48 KiB
  card(
    draw,
    (rx + 0.45, 2.50),
    (rx + 5.15, 3.65),
    [`128x128x32` 三级流水 \ 占 48 KiB（合法高吞吐）],
    fill: green-f,
    stroke-c: green-s,
  )

  // 候选 3：256 KiB 超限
  card(
    draw,
    (rx + 0.45, 0.70),
    (rx + 8.35, 1.90),
    [`256x256x64` 四级流水需 256 KiB（超限淘汰）],
    fill: orange-f,
    stroke-c: orange-s,
  )

  // 96 KiB 物理上限虚线
  let lx = rx + 6.05
  line((lx, 2.15), (lx, 5.45), stroke: (paint: orange-s, thickness: 1.0pt, dash: "dashed"))
  content((lx + 1.25, 4.65), anchor: "center", small(text(fill: orange-s, weight: "bold")[96 KiB \ 物理上限]))
})
