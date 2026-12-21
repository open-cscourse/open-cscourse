// 权重驻留二维脉动阵列数据流：激活按拍倾斜送入并逐拍右移，部分和逐拍下移进入 4 MiB 累加器。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧统一缓冲区 + 按拍倾斜波前示意
  box_role(draw, (0.0, 0.95), (2.25, 3.85), align(center)[#small[*统一缓冲区*] \ #tiny[24 MiB 片上 SRAM\ 按拍倾斜送入\ 激活向量 $X$]], role: c_mem)
  // 上方权重 FIFO
  box_role(draw, (3.65, 4.4), (7.85, 5.05), small[*4 级权重 FIFO（后台预装常驻权重 $W$）*], role: c_dma)
  for c in range(4) {
    let x = 4.1 + c * 1.0
    line((x, 4.4), (x, 3.92), stroke: 0.8pt + c_dma, mark: arrow(c_dma))
  }
  // 4x4 脉动阵列（使用正确 Typst 下标，无花括号）
  for r in range(4) {
    let y = 3.28 - r * 0.72
    line((2.25, y + 0.27), (3.62, y + 0.27), stroke: 0.8pt + c_mem, mark: arrow(c_mem))
    content((2.92, y + 0.45), tiny[$t + #r$])
    for c in range(4) {
      let x = 3.7 + c * 1.0
      let idx = str(r) + str(c)
      box_role(draw, (x, y), (x + 0.78, y + 0.54), tiny[W#sub(idx)], role: c_comp, w: 0.75pt)
      if c < 3 {
        line((x + 0.78, y + 0.27), (x + 1.0, y + 0.27), stroke: 0.65pt + c_comp, mark: arrow(c_comp))
      }
      if r < 3 {
        line((x + 0.39, y), (x + 0.39, y - 0.18), stroke: 0.65pt + c_ctrl, mark: arrow(c_ctrl))
      }
    }
  }
  // 下方宽敞累加器框（充足内边距）
  box_role(draw, (2.7, 0.05), (8.6, 0.78), tiny[*4 MiB 32 位累加器（4096 行双缓冲，部分和不出片）*], role: c_mem)
  for c in range(4) {
    let x = 4.1 + c * 1.0
    line((x, 1.12), (x, 0.78), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
  }

  // 右侧说明卡
  box_role(draw, (8.7, 2.5), (12.5, 3.92), align(center)[#tiny[*局部邻接连线优势*] \ #tiny[算力按 $S^2$ 增长，通路按 $S$ 增长\ 仅相邻单元通信，微米级布线]], role: c_comp, dashed: true)
  box_role(draw, (8.7, 0.85), (12.5, 2.2), align(center)[#tiny[*填充与排空代价*] \ #tiny[边长 $S$ 需 $2S - 2$ 拍建立排空\ 流式长度 $M$ 须远大于 $S$]], role: c_ctrl, dashed: true)
})
