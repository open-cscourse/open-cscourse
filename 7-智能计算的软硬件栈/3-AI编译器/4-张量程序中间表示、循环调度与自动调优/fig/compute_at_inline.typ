// 7.3.4 计算位置移动（compute_at）与算子内联（compute_inline）消除片外中间缓冲
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上泳道 默认独立循环
  box_node(draw, (0.0, 3.8), (17.6, 6.6), [], tone: "grey")
  content((8.8, 6.15), anchor: "center", small[默认独立循环下全尺寸中间矩阵落地片外全局显存])

  box_node(draw, (0.5, 4.2), (5.3, 5.65),
    small[生产者 `matmul` 循环 \ 算出整张中间矩阵 $C$],
    tone: "grey", bg: white)
  line((5.3, 4.92), (6.3, 4.92), stroke: 0.9pt + c_orange, mark: arrow(c_orange))
  box_node(draw, (6.3, 4.2), (11.3, 5.65),
    small[片外全局显存 `C[M, N]` \ 额外读写往返 32 MiB],
    tone: "orange")
  line((11.3, 4.92), (12.3, 4.92), stroke: 0.9pt + c_orange, mark: arrow(c_orange))
  box_node(draw, (12.3, 4.2), (17.1, 5.65),
    small[消费者 `bias_relu` 循环 \ 从片外重读 $C$ 写出 $Y$],
    tone: "grey", bg: white)

  // 中间变换箭头
  line((8.8, 3.75), (8.8, 3.05), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  content((12.4, 3.4), anchor: "center", small(text(fill: c_blue)[施加 `compute_at` 与 `compute_inline`]))

  // 下泳道 分块内联融合
  box_node(draw, (0.0, 0.15), (17.6, 3.0), [], tone: "blue")
  content((8.8, 2.55), anchor: "center", small(text(fill: c_blue)[外层分块循环 `for i_o, j_o` 作用域内部就地流水]))

  box_node(draw, (0.5, 0.55), (5.3, 2.05),
    small[`compute_at` 按需生产 \ 仅计算当前 $B_M times B_N$ 子块],
    tone: "blue", bg: white)
  line((5.3, 1.3), (6.3, 1.3), stroke: 0.9pt + c_green, mark: arrow(c_green))
  box_node(draw, (6.3, 0.55), (11.3, 2.05),
    small[存储折叠为片上 `C_tile` \ 驻留寄存器且零片外落地],
    tone: "green")
  line((11.3, 1.3), (12.3, 1.3), stroke: 0.9pt + c_green, mark: arrow(c_green))
  box_node(draw, (12.3, 0.55), (17.1, 2.05),
    small[`compute_inline` 内联展开 \ 偏置与激活原地代换写回 $Y$],
    tone: "blue", bg: white)
})
