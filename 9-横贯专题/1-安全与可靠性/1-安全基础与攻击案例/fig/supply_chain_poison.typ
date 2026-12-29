// 9.1.1 软件供应链投毒在官方数字签名之前的劫持路径与可复现编译校验
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上泳道：供应链编译与脚本投毒路径
  rect((0, 3.05), (17.3, 6.05), radius: 0.16, fill: bg_orange.lighten(50%), stroke: 0.9pt + c_orange)
  content((8.65, 5.65), anchor: "center", small(text(fill: c_orange)[供应链签名信任劫持路径]))

  box_node(draw, (0.35, 3.40), (4.05, 5.20),
    small[开源仓库或源码\ 审查可见代码洁净], tone: "grey", bg: white)
  line((4.05, 4.30), (4.65, 4.30), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (4.65, 3.40), (8.45, 5.20),
    small[编译机或构建脚本\ 打包瞬间注入载荷], tone: "orange")
  line((8.45, 4.30), (9.05, 4.30), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (9.05, 3.40), (12.85, 5.20),
    small[厂商私钥自动签名\ 带毒产物获合法章], tone: "orange", bg: white)
  line((12.85, 4.30), (13.45, 4.30), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (13.45, 3.40), (16.95, 5.20),
    small[下游自动信任升级\ 运行期挂载后门], tone: "orange")

  // 下泳道：多方独立可复现编译防线
  rect((0, 0.15), (17.3, 2.70), radius: 0.16, fill: bg_green.lighten(50%), stroke: 0.9pt + c_green)
  content((8.65, 2.32), anchor: "center", small(text(fill: c_green)[多方独立可复现编译校验]))

  box_node(draw, (0.35, 0.45), (5.35, 1.90),
    small[锁定源码与软件物料清单], tone: "blue", bg: white)
  line((5.35, 1.18), (6.15, 1.18), stroke: 1.0pt + c_green, mark: arrow(c_green))

  box_node(draw, (6.15, 0.45), (11.15, 1.90),
    small[异构隔离环境独立重编译], tone: "green", bg: white)
  line((11.15, 1.18), (11.95, 1.18), stroke: 1.0pt + c_green, mark: arrow(c_green))

  box_node(draw, (11.95, 0.45), (16.95, 1.90),
    small[比对产物哈希一致方可准入], tone: "green")
})
