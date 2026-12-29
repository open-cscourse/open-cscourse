// 9.1.1 震网跨越物理气隙摆渡与工业总线传感器回放欺骗路径
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧外部区
  rect((0, 0.2), (3.85, 5.7), radius: 0.16, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((1.92, 5.25), anchor: "center", small(text(fill: c_grey)[外部不可信区]))

  box_node(draw, (0.25, 1.65), (3.60, 4.25),
    small[移动 U 盘载体\ 零日快捷方式漏洞\ 盗用合法驱动签名], tone: "orange")

  // 物理气隙隔离墙
  line((4.35, 0.2), (4.35, 5.7), stroke: (paint: bad, thickness: 1.1pt, dash: "dashed"))
  content((4.35, 6.02), anchor: "center", tiny(text(fill: bad)[物理气隙隔离墙]))

  // 工业控制内网区
  rect((4.85, 0.2), (17.3, 5.7), radius: 0.16, fill: bg_blue.lighten(55%), stroke: 0.85pt + c_blue)
  content((11.08, 5.32), anchor: "center", small(text(fill: c_blue)[物理隔离工业控制内网]))

  line((3.60, 2.95), (5.15, 2.95), stroke: 1.1pt + c_orange, mark: arrow(c_orange))
  content((4.38, 3.35), anchor: "center", tiny(text(fill: c_orange)[摆渡穿透]))

  box_node(draw, (5.15, 1.70), (8.95, 4.20),
    small[工程师编程站\ 劫持西门子编程库\ 注入隐蔽控制逻辑], tone: "orange", bg: white)

  // 上分支：监控欺骗回放
  box_node(draw, (9.65, 3.10), (13.35, 4.95),
    small[总线监控拦截层\ 录制 21 秒正常值\ 持续循环伪造回放], tone: "blue")
  box_node(draw, (13.95, 3.10), (17.05, 4.95),
    small[控制室监控大屏\ 始终显示正常转速], tone: "grey", bg: white)

  // 下分支：物理变频破坏
  box_node(draw, (9.65, 0.55), (13.35, 2.45),
    small[工业控制器 PLC\ 交替下发极端频率\ 1410 Hz 与 2 Hz], tone: "orange")
  box_node(draw, (13.95, 0.55), (17.05, 2.45),
    small[高速离心机阵列\ 共振疲劳物理损毁], tone: "orange", bg: white)

  line((8.95, 3.45), (9.65, 4.00), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((13.35, 4.00), (13.95, 4.00), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((8.95, 2.45), (9.65, 1.50), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  line((13.35, 1.50), (13.95, 1.50), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
})
