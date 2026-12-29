#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  content((8.2, 6.25), title-txt[FlashAttention-3 线程束角色分化与双消费者组乒乓重叠流水])
  rect((0.0, 0.0), (16.4, 5.85), radius: 0.15, fill: gray-f, stroke: 0.8pt + gray-s)

  // 左栏角色标签
  rbox(draw, (0.35, 4.25), (3.45, 5.45), [生产者线程束\ #small[驱动 TMA 预取]], fill: blue-f, stroke: blue-s)
  rbox(draw, (0.35, 2.40), (3.45, 3.75), [消费者组一\ #small[处理查询块 $Q_1$]], fill: green-f, stroke: green-s)
  rbox(draw, (0.35, 0.55), (3.45, 1.90), [消费者组二\ #small[处理查询块 $Q_2$]], fill: orange-f, stroke: orange-s)

  // 时间轴槽位
  rbox(draw, (3.85, 4.25), (7.80, 5.45), [异步搬运 $K_1, V_1$], fill: blue-f, stroke: blue-s)
  rbox(draw, (8.00, 4.25), (11.95, 5.45), [异步搬运 $K_2, V_2$], fill: blue-f, stroke: blue-s)
  rbox(draw, (12.15, 4.25), (16.05, 5.45), [异步搬运 $K_3, V_3$], fill: blue-f, stroke: blue-s)

  // 消费者组一：张量核心 -> SFU -> 张量核心
  rbox(draw, (3.85, 2.40), (7.80, 3.75), [张量核心矩阵乘\ #small[`WGMMA` 算 $Q_1 K_1^top$]], fill: green-f, stroke: green-s)
  rbox(draw, (8.00, 2.40), (11.95, 3.75), [特殊函数单元\ #small[指数与在线重缩放]], fill: orange-f, stroke: orange-s)
  rbox(draw, (12.15, 2.40), (16.05, 3.75), [张量核心矩阵乘\ #small[算 $P_1 V_1$ 与 $Q_1 K_2^top$]], fill: green-f, stroke: green-s)

  // 消费者组二：错开半拍，SFU -> 张量核心 -> SFU
  rbox(draw, (3.85, 0.55), (7.80, 1.90), [特殊函数单元\ #small[上一轮指数重缩放]], fill: orange-f, stroke: orange-s)
  rbox(draw, (8.00, 0.55), (11.95, 1.90), [张量核心矩阵乘\ #small[`WGMMA` 算 $Q_2 K_1^top$]], fill: green-f, stroke: green-s)
  rbox(draw, (12.15, 0.55), (16.05, 1.90), [特殊函数单元\ #small[指数与在线重缩放]], fill: orange-f, stroke: orange-s)

  // 时间推进箭头
  line((3.85, 0.22), (16.05, 0.22), stroke: 0.8pt + gray-s, mark: arr(gray-s))
})
