// 7.4.8 两阶段外部临时工作区无状态借用协议
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部深度学习框架执行器
  box_node(draw, (0.0, 5.10), (18.0, 6.45),
    [
      #text(fill: ink, weight: "medium")[深度学习框架执行器] \
      #small[统一管理异步设备流与块状缓存显存池，维持静态计算图固定地址]
    ],
    tone: "grey")

  // 底部算子库调度器与微内核
  box_node(draw, (0.0, 0.0), (18.0, 1.35),
    [
      #text(fill: c_blue, weight: "medium")[算子库调度器与无状态微内核实例] \
      #small[核函数发射路径禁止内部调用驱动分配显存（如 Split-K 借用外部缓冲区）]
    ],
    tone: "blue")

  // 中间四步时序卡片
  box_node(draw, (0.20, 2.40), (4.35, 4.05),
    [
      #text(fill: c_blue, weight: "medium")[1. 阶段一查询] \
      #small[传描述符与显存上限]
    ],
    tone: "blue", bg: white)
  line((2.27, 5.10), (2.27, 4.08), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
  line((2.27, 2.40), (2.27, 1.38), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (4.68, 2.40), (8.83, 4.05),
    [
      #text(fill: c_orange, weight: "medium")[2. 返回所需字节] \
      #small[过滤选优算得 `ws_bytes`]
    ],
    tone: "orange")
  line((6.75, 1.35), (6.75, 2.37), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
  line((6.75, 4.05), (6.75, 5.07), stroke: 0.85pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (9.16, 2.40), (13.31, 4.05),
    [
      #text(fill: c_green, weight: "medium")[3. 显存池切片] \
      #small[指针偏移零同步借出]
    ],
    tone: "green")
  line((11.23, 5.10), (11.23, 4.08), stroke: 0.85pt + c_green, mark: arrow(c_green))

  box_node(draw, (13.64, 2.40), (17.80, 4.05),
    [
      #text(fill: c_green, weight: "medium")[4. 阶段二执行] \
      #small[传工作区指针并按流回收]
    ],
    tone: "green")
  line((13.31, 3.22), (13.61, 3.22), stroke: 0.85pt + c_green, mark: arrow(c_green))
  line((15.72, 2.40), (15.72, 1.38), stroke: 0.85pt + c_green, mark: arrow(c_green))
})
