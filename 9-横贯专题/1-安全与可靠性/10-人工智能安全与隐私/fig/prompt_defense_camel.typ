// 提示注入系统级确定性防御：双模型隔离（CaMeL）与能力凭证沙箱
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.6, 7.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 6.78), anchor: "center", text(fill: green)[模型外防御：控制数据隔离与能力凭证网关])

  boxnode(draw, (0.4, 4.15), (3.4, 6.1),
    small(text(fill: blue)[可信用户请求\ 输入并行护栏]),
    bg: blue_bg, c: blue)
  line((3.4, 5.12), (4.3, 5.12), stroke: 0.9pt + blue, mark: arrow(blue))

  boxnode(draw, (4.3, 4.15), (8.9, 6.1),
    small(text(fill: blue)[特权规划器（Planner）\ 仅读可信请求\ 冻结调用计划]),
    bg: blue_bg, c: blue)

  boxnode(draw, (0.4, 1.05), (3.4, 3.0),
    small(text(fill: redc)[不可信数据\ 网页 / 邮件]),
    bg: red_bg, c: redc)
  line((3.4, 2.02), (4.3, 2.02), stroke: 0.9pt + orange, mark: arrow(orange))

  boxnode(draw, (4.3, 1.05), (8.9, 3.0),
    small(text(fill: orange)[受限阅读器（Reader）\ 零工具权限\ 输出污点结构值]),
    bg: orange_bg, c: orange)

  line((4.1, 3.58), (9.1, 3.58), stroke: (paint: green, thickness: 0.9pt, dash: "dashed"))
  content((6.6, 3.58), anchor: "center", box(fill: slate_bg, inset: 2pt, tiny(text(fill: green)[控制流与数据流分离])))

  line((8.9, 5.12), (10.1, 4.3), stroke: 0.9pt + blue, mark: arrow(blue))
  line((8.9, 2.02), (10.1, 2.9), stroke: 0.9pt + orange, mark: arrow(orange))

  boxnode(draw, (10.1, 1.35), (14.2, 5.8),
    small(text(fill: green)[确定性能力凭证网关\ 校验 HMAC 令牌\ 工具与域名白名单\ 污点值禁入路由\ 高危 HITL 审批]),
    bg: green_bg, c: green)

  line((14.2, 3.58), (15.0, 3.58), stroke: 0.9pt + green, mark: arrow(green))

  boxnode(draw, (15.0, 1.35), (17.2, 5.8),
    small(text(fill: slate)[微虚机沙箱\ 严格 CSP\ 输出护栏]),
    bg: white, c: slate)

  content((8.8, 0.42), anchor: "center", tiny(text(fill: slate)[脏文本困于无权沙箱，边界代码确定性阻断越权]))
})
