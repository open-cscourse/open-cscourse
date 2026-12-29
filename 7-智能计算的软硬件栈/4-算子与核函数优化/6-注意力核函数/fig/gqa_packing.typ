#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：未打包逐头解码
  content((3.7, 6.75), title-txt[未打包逐头解码（退化为矩阵向量乘）])
  rect((0.0, 0.0), (7.4, 6.35), radius: 0.15, fill: gray-f, stroke: 0.8pt + gray-s)

  rbox(draw, (0.45, 4.95), (2.45, 5.95), small[查询头 $1$\ $1 times d$], fill: blue-f, stroke: blue-s)
  rbox(draw, (2.70, 4.95), (4.70, 5.95), small[查询头 $2$\ $1 times d$], fill: blue-f, stroke: blue-s)
  rbox(draw, (4.95, 4.95), (6.95, 5.95), small[查询头 $G$\ $1 times d$], fill: blue-f, stroke: blue-s)

  for cx in (1.45, 3.70, 5.95) {
    line((cx, 4.95), (cx, 4.20), stroke: 0.85pt + bad, mark: arr(bad))
  }

  rbox(draw, (0.45, 2.55), (6.95, 4.20), [共享键值块 $K_j, V_j$ 被重复加载 $G$ 次\ #small[单行向量无法填满张量核心矩阵指令]], fill: bad-bg, stroke: bad)
  line((3.7, 2.55), (3.7, 1.90), stroke: 0.85pt + bad, mark: arr(bad))
  rbox(draw, (0.45, 0.40), (6.95, 1.90), [算术强度仅约 1 FLOP/Byte\ #small[完全受限于片外显存带宽]], fill: white, stroke: bad)

  // 右面板：GQA 头组打包矩阵化
  content((12.3, 6.75), title-txt[GQA 头组打包（折叠为稠密矩阵乘）])
  rect((8.2, 0.0), (16.4, 6.35), radius: 0.15, fill: gray-f, stroke: 0.8pt + green-s)

  rbox(draw, (8.65, 4.85), (15.95, 5.95), [同组 $G$ 个查询头打包为 $Q_"group" in RR^(G times d)$], fill: blue-f, stroke: blue-s)
  line((12.3, 4.85), (12.3, 4.20), stroke: 0.85pt + green-s, mark: arr(green-s))

  rbox(draw, (8.65, 2.55), (15.95, 4.20), [共享键值块 $K_j, V_j$ 单次读入片上 SRAM\ #small[调用张量核心执行 $(G times d) times (d times B_c)$]], fill: green-f, stroke: green-s)
  line((12.3, 2.55), (12.3, 1.90), stroke: 0.85pt + green-s, mark: arr(green-s))
  rbox(draw, (8.65, 0.40), (15.95, 1.90), [键值读取复用 $G$ 倍，算术强度跃升\ #small[$G=8$ 时由 0.992 升至 7.529 FLOP/Byte]], fill: orange-f, stroke: orange-s)
})
