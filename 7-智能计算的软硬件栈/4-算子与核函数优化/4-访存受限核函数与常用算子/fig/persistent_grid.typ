// 微小核函数频繁启动气泡对比持久化网格跨步循环、CUDA 图与寄存器预取流水。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上栏：逐算子独立发射时间线
  content((0.15, 7.65), anchor: "west", text(fill: org_s)[逐核独立下发时间线（主机驱动开销 3 至 10 us 高于设备微秒级耗时）])
  for i in range(3) {
    let x0 = 0.20 + i * 5.85
    box_node(draw, (x0, 6.15), (x0 + 2.65, 7.20), small[驱动下发], tone: "orange")
    line((x0 + 2.65, 6.65), (x0 + 2.95, 6.65), stroke: 0.75pt + org_s, mark: arrow(org_s))
    box_node(draw, (x0 + 2.98, 6.15), (x0 + 4.42, 7.20), small[核执行], tone: "slate", bg: white)
    if i < 2 {
      box_node(draw, (x0 + 4.48, 6.15), (x0 + 5.75, 7.20), small[空泡], tone: "orange", bg: white)
    }
  }

  // 中栏：持久化网格跨步循环 + CUDA 图单次提交
  content((0.15, 5.35), anchor: "west", text(fill: blue_s)[持久化网格跨步循环与 CUDA 图单次提交（消除核间调度空泡）])
  box_node(draw, (0.20, 3.85), (3.10, 4.90), small[单次图提交], tone: "blue")
  line((3.10, 4.38), (3.55, 4.38), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  for k in range(4) {
    let gx = 3.60 + k * 3.50
    box_node(draw, (gx, 3.85), (gx + 3.40, 4.90), small[常驻块跨步批次 $#k$], tone: "blue", bg: white)
  }

  // 下栏：循环内双寄存器预取软件流水
  content((0.15, 3.05), anchor: "west", text(fill: grn_s)[网格跨步循环内的寄存器预取软件流水（重叠显存读取延迟与片上算术）])
  box_node(draw, (0.20, 1.55), (4.60, 2.60), small[预取批次 0 入 `reg_next`], tone: "green", bg: white)
  box_node(draw, (4.75, 1.55), (9.15, 2.60), small[预取批次 1 入 `reg_next`], tone: "green")
  box_node(draw, (9.30, 1.55), (13.70, 2.60), small[预取批次 2 入 `reg_next`], tone: "green")

  box_node(draw, (4.75, 0.25), (9.15, 1.30), small[算术写回批次 0 (`reg_curr`)], tone: "blue")
  box_node(draw, (9.30, 0.25), (13.70, 1.30), small[算术写回批次 1 (`reg_curr`)], tone: "blue")
  box_node(draw, (13.85, 0.25), (17.55, 1.30), small[算术写回批次 2], tone: "blue")
})
