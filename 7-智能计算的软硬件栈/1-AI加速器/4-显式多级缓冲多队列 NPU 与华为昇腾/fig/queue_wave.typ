// 三队列（MTE / Cube / Vector）串行阻塞与软件事件同步异步流水的多轨道波形对照（code/ascend_sim.c）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半部：串行阻塞模式（2368 拍，利用率 43.2%）
  content((0.0, 4.45), anchor: "west", small[*串行阻塞等待（总耗时 2368 拍，Cube 利用率仅 43.2%）*])
  content((-0.18, 3.85), anchor: "east", tiny[单轨排队])
  let sx = 0.0
  for i in range(2) {
    box_role(draw, (sx, 3.6), (sx + 1.15, 4.1), tiny[MTE 入 #i], role: c_dma, w: 0.65pt)
    box_role(draw, (sx + 1.2, 3.6), (sx + 2.35, 4.1), tiny[Cube #i], role: c_comp, w: 0.65pt)
    box_role(draw, (sx + 2.4, 3.6), (sx + 3.25, 4.1), tiny[Vec #i], role: c_mem, w: 0.65pt)
    box_role(draw, (sx + 3.3, 3.6), (sx + 4.35, 4.1), tiny[MTE 出 #i], role: c_inter, w: 0.65pt)
    sx += 4.5
  }
  content((9.4, 3.85), anchor: "west", tiny[…… 逐块串行等待])

  line((0.0, 3.28), (11.5, 3.28), stroke: (paint: luma(200), thickness: 0.65pt, dash: "dashed"))

  // 下半部：软件事件同步三队列异步重叠（1096 拍，利用率 93.4%，加速 2.16 倍）
  content((0.0, 2.95), anchor: "west", small[*软件事件同步异步流水（总耗时 1096 拍，Cube 利用率 93.4%，加速 2.16 倍）*])
  content((-0.18, 2.38), anchor: "east", tiny[MTE 搬入])
  content((-0.18, 1.74), anchor: "east", tiny[Cube 矩阵])
  content((-0.18, 1.10), anchor: "east", tiny[Vector 激活])
  content((-0.18, 0.46), anchor: "east", tiny[MTE 写回])

  for i in range(4) {
    let x = i * 1.2
    box_role(draw, (x, 2.16), (x + 1.15, 2.6), tiny[入 #i], role: c_dma, w: 0.65pt)
    box_role(draw, (x + 1.2, 1.52), (x + 2.35, 1.96), tiny[算 #i], role: c_comp, w: 0.75pt)
    box_role(draw, (x + 2.4, 0.88), (x + 3.15, 1.32), tiny[激 #i], role: c_mem, w: 0.65pt)
    box_role(draw, (x + 3.2, 0.24), (x + 4.1, 0.68), tiny[出 #i], role: c_inter, w: 0.65pt)
    if i < 2 {
      line((x + 1.15, 2.16), (x + 1.25, 1.96), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
      line((x + 2.35, 1.52), (x + 2.45, 1.32), stroke: 0.8pt + c_ctrl, mark: arrow(c_ctrl))
    }
  }
  content((9.45, 1.95), align(center)[#tiny(text(fill: c_ctrl)[*橙色箭头 = 软件事件同步*]) \ #tiny[同步写错不致算错结果，] \ #tiny[但会让流水塌陷回串行]])
})
