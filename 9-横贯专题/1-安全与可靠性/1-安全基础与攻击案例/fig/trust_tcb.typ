// 9.1.1 脆弱单体架构与最小可信计算基隔离架构对照
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧面板：脆弱单体架构
  rect((0, 0.1), (8.1, 6.7), radius: 0.16, fill: bg_orange.lighten(55%), stroke: 0.9pt + c_orange)
  content((4.05, 6.28), anchor: "center", small(text(fill: c_orange)[脆弱单体架构（庞大 TCB）]))

  box_node(draw, (0.3, 3.85), (3.25, 5.45),
    small[外部畸形报文\ 直达特权进程], tone: "orange", bg: white)

  box_node(draw, (0.3, 1.15), (3.25, 2.75),
    small[遗留调试端口\ 绕过鉴权检查], tone: "orange")

  rect((3.7, 0.45), (7.8, 5.80), radius: 0.14, fill: white,
    stroke: (paint: c_orange, thickness: 0.9pt, dash: "dashed"))
  content((5.75, 5.48), anchor: "center", tiny(text(fill: c_orange)[单体特权域 TCB]))

  box_node(draw, (3.95, 3.85), (7.55, 5.05),
    small[复杂协议解析器], tone: "orange")
  box_node(draw, (3.95, 2.30), (7.55, 3.50),
    small[核心业务存储库], tone: "grey")
  box_node(draw, (3.95, 0.75), (7.55, 1.95),
    small[根私钥管理模块], tone: "orange")

  line((3.25, 4.55), (3.95, 4.55), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  line((5.75, 3.85), (5.75, 3.50), stroke: 0.9pt + c_orange, mark: arrow(c_orange))
  line((5.75, 2.30), (5.75, 1.95), stroke: 0.9pt + c_orange, mark: arrow(c_orange))
  line((3.25, 1.95), (3.60, 1.95), (3.60, 1.35), (3.95, 1.35),
    stroke: (paint: bad, thickness: 1.0pt, dash: "densely-dotted"), mark: arrow(bad))

  // 中间演进箭头
  line((8.25, 3.40), (8.95, 3.40), stroke: 1.1pt + c_blue, mark: arrow(c_blue))
  content((8.60, 3.95), anchor: "center", tiny(text(fill: c_blue)[剥离\ 沙箱]))

  // 右侧面板：最小可信计算基隔离架构
  rect((9.1, 0.1), (17.3, 6.7), radius: 0.16, fill: bg_green.lighten(55%), stroke: 0.9pt + c_green)
  content((13.2, 6.28), anchor: "center", small(text(fill: c_green)[最小可信计算基隔离架构]))

  box_node(draw, (9.4, 3.95), (12.35, 5.45),
    small[不可信外部流\ 收敛单一入口], tone: "grey", bg: white)

  box_node(draw, (9.4, 1.10), (12.35, 3.20),
    small[受限解析沙箱\ 移出 TCB 之外\ 仅持纯算权限], tone: "blue", bg: white)

  line((10.88, 3.95), (10.88, 3.20), stroke: 0.95pt + c_blue, mark: arrow(c_blue))

  rect((12.8, 0.45), (17.0, 5.80), radius: 0.14, fill: white,
    stroke: (paint: c_green, thickness: 1.0pt, dash: "dashed"))
  content((14.9, 5.48), anchor: "center", tiny(text(fill: c_green)[精简可审计 TCB]))

  box_node(draw, (13.05, 3.70), (16.75, 5.10),
    small[参考监视器\ 完全仲裁与白名单], tone: "green")
  box_node(draw, (13.05, 2.20), (16.75, 3.35),
    small[双凭证特权分离], tone: "blue")
  box_node(draw, (13.05, 0.75), (16.75, 1.90),
    small[隔离密钥与审计], tone: "green")

  line((12.35, 2.15), (12.60, 2.15), (12.60, 4.40), (13.05, 4.40),
    stroke: 1.0pt + c_green, mark: arrow(c_green))
  line((14.90, 3.70), (14.90, 3.35), stroke: 0.9pt + c_green, mark: arrow(c_green))
  line((14.90, 2.20), (14.90, 1.90), stroke: 0.9pt + c_green, mark: arrow(c_green))
})
