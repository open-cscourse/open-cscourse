// 三跳洋葱路由（Tor）渐进密钥协商与 514 B 定长信元逐层剥壳
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.58), anchor: "center", [三跳洋葱路由 514 B 定长信元逐跳剥壳])

  // 五个实体节点
  boxnode(draw, (0.4, 4.8), (3.3, 6.75),
    small(text(fill: blue)[客户端\ 协商\ $K_1, K_2, K_3$]),
    bg: blue_bg, c: blue, w: 1.0pt)

  boxnode(draw, (4.0, 4.8), (6.9, 6.75),
    small(text(fill: orange)[入口守卫\ 剥 $K_1$\ 仅知源 IP]),
    bg: orange_bg, c: orange)

  boxnode(draw, (7.6, 4.8), (10.5, 6.75),
    small(text(fill: orange)[中间中继\ 剥 $K_2$\ 源宿皆隐]),
    bg: orange_bg, c: orange)

  boxnode(draw, (11.2, 4.8), (14.1, 6.75),
    small(text(fill: orange)[出口中继\ 剥 $K_3$ 验签\ 仅知目标]),
    bg: orange_bg, c: orange)

  boxnode(draw, (14.8, 4.8), (17.2, 6.75),
    small(text(fill: green)[目标站点\ 叠加\ HTTPS]),
    bg: green_bg, c: green)

  // 连线
  line((3.3, 5.78), (4.0, 5.78), stroke: 0.9pt + blue, mark: arrow(blue))
  line((6.9, 5.78), (7.6, 5.78), stroke: 0.9pt + orange, mark: arrow(orange))
  line((10.5, 5.78), (11.2, 5.78), stroke: 0.9pt + orange, mark: arrow(orange))
  line((14.1, 5.78), (14.8, 5.78), stroke: 0.9pt + green, mark: arrow(green))

  // 信元形态演化带
  boxnode(draw, (0.4, 2.5), (5.5, 4.05),
    small([$E_(K_1)(E_(K_2)(E_(K_3)("Tag" || M)))$\ 线上恒定 514 B]),
    bg: white, c: blue)

  line((5.5, 3.28), (6.15, 3.28), stroke: 0.8pt + slate, mark: arrow(slate))

  boxnode(draw, (6.15, 2.5), (11.45, 4.05),
    small([$E_(K_2)(E_(K_3)("Tag" || M)) -> E_(K_3)(dots.c)$\ 原地流式解密恒定 514 B]),
    bg: white, c: orange)

  line((11.45, 3.28), (12.1, 3.28), stroke: 0.8pt + slate, mark: arrow(slate))

  boxnode(draw, (12.1, 2.5), (17.2, 4.05),
    small([核验 16 B 端到端标签\ 阻断按位篡改追踪]),
    bg: white, c: green)

  // 底部安全边界说明
  boxnode(draw, (0.4, 0.4), (8.5, 1.9),
    small(text(fill: green)[单点中继无法关联源宿\ 固定入口守卫压低首尾同陷]),
    bg: green_bg, c: green)

  boxnode(draw, (9.1, 0.4), (17.2, 1.9),
    small(text(fill: blue)[.onion 隐藏服务六跳对接\ 客户与服务端在会合点汇合]),
    bg: blue_bg, c: blue)
})
