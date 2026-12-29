// 7.4.8 达芬奇四级片上存储层次与 Ascend C 逻辑位置 TPosition 映射
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧片外全局存储 GM (x: 0 .. 3.6)
  box_node(draw, (0.0, 1.50), (3.60, 7.35),
    [
      #text(fill: ink, weight: "medium")[片外全局存储 GM] \
      #text(fill: c_blue)[`GlobalTensor`] \
      #small[HBM 与片上共享 L2 \ 遵守 32 字节对齐]
    ],
    tone: "grey")

  // 右侧 AI Core 核内片上存储 (x: 4.75 .. 17.90)
  rect((4.75, 1.50), (17.90, 7.35), radius: 0.16, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((11.32, 6.95), anchor: "center", text(fill: ink, weight: "medium")[AI Core 核内显式片上存储（`LocalTensor` 作用域）])

  // 上半部分 矩阵通路
  box_node(draw, (5.05, 4.55), (7.65, 6.45),
    [
      #text(fill: c_blue, weight: "medium")[L1 缓冲] \
      #small[`A1` 与 `B1`]
    ],
    tone: "blue")

  box_node(draw, (8.50, 5.58), (11.25, 6.48),
    small[#text(fill: c_blue, weight: "medium")[L0A（`A2`）]],
    tone: "blue")
  box_node(draw, (8.50, 4.52), (11.25, 5.42),
    small[#text(fill: c_blue, weight: "medium")[L0B（`B2`）]],
    tone: "blue")

  line((7.65, 5.88), (8.47, 6.02), stroke: 0.8pt + c_blue, mark: arrow(c_blue))
  line((7.65, 5.12), (8.47, 4.98), stroke: 0.8pt + c_blue, mark: arrow(c_blue))
  content((8.07, 5.50), anchor: "center", tiny[MTE1])

  box_node(draw, (11.85, 4.55), (14.35, 6.45),
    [
      #text(fill: c_orange, weight: "medium")[16³ Cube] \
      #small[矩阵乘加]
    ],
    tone: "orange")
  line((11.25, 6.02), (11.82, 5.75), stroke: 0.8pt + c_orange, mark: arrow(c_orange))
  line((11.25, 4.98), (11.82, 5.25), stroke: 0.8pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (14.95, 4.55), (17.55, 6.45),
    [
      #text(fill: c_orange, weight: "medium")[累加器 L0C] \
      #small[位置 `CO1`]
    ],
    tone: "orange", bg: white)
  line((14.35, 5.50), (14.92, 5.50), stroke: 0.8pt + c_orange, mark: arrow(c_orange))

  // 下半部分 统一缓冲 UB 向量与出口通路
  rect((5.05, 1.75), (17.55, 3.95), radius: 0.14, fill: white, stroke: 0.75pt + c_grey)
  content((11.30, 3.62), anchor: "center", small[统一缓冲 UB（向量计算与唯一写回出口）])

  box_node(draw, (5.35, 1.98), (8.60, 3.25),
    [
      #text(fill: c_blue, weight: "medium")[输入区 `VECIN`] \
      #tiny[`TQue` 输入槽]
    ],
    tone: "blue")

  box_node(draw, (9.25, 1.98), (13.55, 3.25),
    [
      #text(fill: c_green, weight: "medium")[Vector 向量单元] \
      #tiny[配合临时缓冲 `VECCALC`]
    ],
    tone: "green")

  box_node(draw, (14.20, 1.98), (17.25, 3.25),
    [
      #text(fill: c_blue, weight: "medium")[输出区 `VECOUT`] \
      #tiny[`TQue` 输出槽]
    ],
    tone: "blue")

  line((8.60, 2.62), (9.22, 2.62), stroke: 0.8pt + c_green, mark: arrow(c_green))
  line((13.55, 2.62), (14.17, 2.62), stroke: 0.8pt + c_green, mark: arrow(c_green))

  // L0C 下移至 UB 输出区
  line((16.25, 4.55), (16.25, 3.28), stroke: 0.8pt + c_orange, mark: arrow(c_orange))
  content((16.10, 4.22), anchor: "east", tiny[随路转换])

  // MTE2 搬入与 MTE3 写回
  line((3.60, 5.50), (5.02, 5.50), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  content((4.18, 5.76), anchor: "center", tiny(text(fill: c_blue)[MTE2]))

  line((3.60, 2.80), (5.32, 2.80), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  content((4.18, 3.06), anchor: "center", tiny(text(fill: c_blue)[MTE2]))

  line((15.72, 1.98), (15.72, 1.32), (4.18, 1.32), (4.18, 2.05), (3.63, 2.05),
    stroke: 0.9pt + c_orange, mark: arrow(c_orange))
  content((9.95, 1.10), anchor: "center", tiny(text(fill: c_orange)[MTE3 统一写回通路]))

  // 底部 TPipe / TQue 横幅
  box_node(draw, (0.0, 0.0), (17.90, 0.88),
    small[#text(fill: c_blue, weight: "medium")[`TPipe` 管道与 `TQue` 队列] 在初始化期静态切分片上槽位，借出入队原语自动补齐跨队列硬件事件同步],
    tone: "blue")
})
