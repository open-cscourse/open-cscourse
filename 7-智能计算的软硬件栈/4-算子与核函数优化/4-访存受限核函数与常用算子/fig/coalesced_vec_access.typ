// 跨步非合并访存对比 128 位宽向量化合并突发传输与片上寄存器融合。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上栏：跨步非合并访存
  content((0.1, 7.55), anchor: "west", text(fill: org_s)[跨步非合并标量访存（大步长散落至多条缓存行，带宽利用率跌至 1/32）])
  for i in range(4) {
    let x0 = 0.2 + i * 4.35
    box_node(draw, (x0, 6.05), (x0 + 2.35, 7.10), small[线程 $T_#i$], tone: "orange", bg: white)
    line((x0 + 1.18, 6.05), (x0 + 1.95, 5.25), stroke: 0.8pt + org_s, mark: arrow(org_s))
    box_node(draw, (x0, 4.05), (x0 + 3.95, 5.22), small[128B 缓存行 $#i$（仅用 4B）], tone: "orange")
  }

  // 下栏：连续对齐合并访存 + float4 向量化 + 片上融合
  content((0.1, 3.25), anchor: "west", text(fill: blue_s)[连续对齐 128 位向量化合并突发传输与片上寄存器融合])
  for i in range(4) {
    let x0 = 0.2 + i * 2.55
    box_node(draw, (x0, 1.85), (x0 + 2.30, 2.85), small[$T_#i$ 读 `float4`], tone: "blue")
    line((x0 + 1.15, 1.85), (x0 + 1.15, 1.25), stroke: 0.8pt + blue_s, mark: arrow(blue_s))
  }
  box_node(draw, (0.2, 0.05), (10.15, 1.22), small[连续 128B 缓存行突发块（有效字节利用率 100%）], tone: "blue", bg: white)

  line((10.30, 2.35), (11.20, 2.35), stroke: 0.9pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (11.25, 0.05), (17.55, 2.85),
    small[寄存器连续执行多步算术\ 省去中间张量 HBM 往返\ 单趟合并写出最终结果], tone: "green")
})
