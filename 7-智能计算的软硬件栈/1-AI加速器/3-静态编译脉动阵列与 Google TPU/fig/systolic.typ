// 权重驻留二维脉动阵列数据流：激活向右逐拍推进，部分和向下逐拍累加，仅邻接互联。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧统一缓冲区送入激活
  box_role(draw, (0.0, 0.95), (2.2, 3.85), align(center)[#small[*统一缓冲区*] \ #tiny[按拍倾斜送入\ 激活向量 $X$]], role: c_mem)
  // 上方权重 FIFO 预装权重
  box_role(draw, (3.4, 4.35), (7.6, 5.05), small[*4 级权重 FIFO（预装常驻权重 $W$）*], role: c_dma)
  for c in range(4) {
    let x = 3.85 + c * 1.0
    line((x, 4.35), (x, 3.92), stroke: 0.8pt + c_dma, mark: arrow(c_dma))
  }
  // 4x4 脉动阵列示意
  for r in range(4) {
    let y = 3.25 - r * 0.72
    line((2.2, y + 0.28), (3.35, y + 0.28), stroke: 0.8pt + c_mem, mark: arrow(c_mem))
    for c in range(4) {
      let x = 3.45 + c * 1.0
      box_role(draw, (x, y), (x + 0.78, y + 0.54), tiny[$W_{#r#c}$], role: c_comp, w: 0.7pt)
      if c < 3 {
        line((x + 0.78, y + 0.27), (x + 1.0, y + 0.27), stroke: 0.6pt + c_comp, mark: arrow(c_comp))
      }
      if r < 3 {
        line((x + 0.39, y), (x + 0.39, y - 0.18), stroke: 0.6pt + c_ctrl, mark: arrow(c_ctrl))
      }
    }
  }
  // 下方累加器
  box_role(draw, (3.4, 0.05), (7.6, 0.78), small[*32 位累加器（4 MiB，双缓冲承接部分和）*], role: c_mem)
  for c in range(4) {
    let x = 3.85 + c * 1.0
    line((x, 1.08), (x, 0.78), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
  }

  // 右侧说明卡片
  box_role(draw, (8.3, 2.35), (12.2, 3.85), align(center)[#tiny[*局部邻接连线优势*] \ #tiny[算力按 $S^2$ 增长，通路按 $S$ 增长\ 仅相邻单元通信，微米级布线]], role: c_comp, dashed: true)
  box_role(draw, (8.3, 0.65), (12.2, 2.05), align(center)[#tiny[*填充与排空代价*] \ #tiny[边长 $S$ 需 $2S - 2$ 拍建立排空\ 流式长度 $M$ 须远大于 $S$]], role: c_ctrl, dashed: true)
})
