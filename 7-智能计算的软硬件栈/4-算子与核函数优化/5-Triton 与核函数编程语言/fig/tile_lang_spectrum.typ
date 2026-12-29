// 三类核函数编程语言在各硬件抽象层上的程序员与编译器职责边界对比
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 列标题
  card(draw, (3.1, 5.35), (7.6, 6.35), text(weight: "bold")[CUDA / Ascend C], fill: grey-f, stroke-c: grey-s)
  card(draw, (7.9, 5.35), (12.4, 6.35), text(weight: "bold", fill: blue-s)[显式块语言 TileLang], fill: blue-f, stroke-c: blue-s)
  card(draw, (12.7, 5.35), (17.2, 6.35), text(weight: "bold", fill: green-s)[全自动块语言 Triton], fill: green-f, stroke-c: green-s)

  // 左侧三层标签
  let row-ys = ((3.80, 5.00, [宏观张量分块]), (2.30, 3.50, [共享内存流水]), (0.80, 2.00, [线程与屏障]))
  for (y0, y1, rlabel) in row-ys {
    card(draw, (0.0, y0), (2.80, y1), text(weight: "bold")[#rlabel], fill: grey-f, stroke-c: grey-s)
  }

  // 第一行：宏观张量分块
  card(draw, (3.1, 3.80), (7.6, 5.00), small[手工换算线程块坐标], fill: orange-f, stroke-c: orange-s)
  card(draw, (7.9, 3.80), (12.4, 5.00), small[张量块网格与块拷贝], fill: blue-f, stroke-c: blue-s)
  card(draw, (12.7, 3.80), (17.2, 5.00), small[`program_id` 与块掩码], fill: blue-f, stroke-c: blue-s)

  // 第二行：共享内存与流水
  card(draw, (3.1, 2.30), (7.6, 3.50), small[手工声明数组与双缓冲], fill: orange-f, stroke-c: orange-s)
  card(draw, (7.9, 2.30), (12.4, 3.50), small[显式声明共享块与流水], fill: blue-f, stroke-c: blue-s)
  card(draw, (12.7, 2.30), (17.2, 3.50), small[TTGIR 自动分配多缓冲], fill: green-f, stroke-c: green-s)

  // 第三行：线程映射与屏障
  card(draw, (3.1, 0.80), (7.6, 2.00), small[手工消冲突并插屏障], fill: orange-f, stroke-c: orange-s)
  card(draw, (7.9, 0.80), (12.4, 2.00), small[自动推导异或与屏障], fill: green-f, stroke-c: green-s)
  card(draw, (12.7, 0.80), (17.2, 2.00), small[TTGIR 自动映射指令], fill: green-f, stroke-c: green-s)

  // 图例说明
  content((5.2, 0.25), anchor: "center", small(text(fill: orange-s)[橙色为手工管硬件细节]))
  content((10.5, 0.25), anchor: "center", small(text(fill: blue-s)[蓝色为声明高层块结构]))
  content((15.1, 0.25), anchor: "center", small(text(fill: green-s)[绿色为编译器自动生成]))
})
