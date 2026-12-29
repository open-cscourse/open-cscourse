// 9.1.1 极低攻击基率下的单检测器假阳性放大漏斗与双源正交关联降噪
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 第 1 列：线上总流量基数
  box_node(draw, (0.2, 1.15), (3.95, 4.35),
    small[线上总事件流\ $N = 10^7$ 次事件\ 真实攻击 100 次\ 正常 9,999,900 次],
    tone: "grey", bg: white)

  // 第 2 列：真阳性与假阳性分流
  box_node(draw, (4.65, 2.95), (8.65, 4.70),
    small[真阳性检出 99.9%\ 捕获约 99.9 条攻击], tone: "green")

  box_node(draw, (4.65, 0.80), (8.65, 2.55),
    small[假阳性误报 0.1%\ 误触发约 10,000 条], tone: "orange")

  line((3.95, 3.25), (4.65, 3.80), stroke: 0.95pt + c_green, mark: arrow(c_green))
  line((3.95, 2.25), (4.65, 1.70), stroke: 0.95pt + c_orange, mark: arrow(c_orange))

  // 第 3 列：单检测器告警池
  box_node(draw, (9.35, 1.05), (12.95, 4.45),
    small[单路检测告警池\ 总告警约 10,100 条\ 精确率仅 0.99%\ 诱发运营告警疲劳],
    tone: "orange")

  line((8.65, 3.80), (9.35, 3.25), stroke: 0.95pt + c_green, mark: arrow(c_green))
  line((8.65, 1.70), (9.35, 2.25), stroke: 0.95pt + c_orange, mark: arrow(c_orange))

  // 第 4 列：双源正交关联后
  line((12.95, 2.75), (13.65, 2.75), stroke: 1.1pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (13.65, 1.05), (17.30, 4.45),
    small[网络加主机双源关联\ 联合误报率 $10^(-6)$\ 假阳性骤降至 10 条\ 精确率升至 90.9%],
    tone: "blue")
})
