// 抗深度包检测协议混淆与内容寻址纠删码抗删除发布架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上栏：抗审查传输层混淆
  rect((0, 4.3), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((8.8, 7.58), anchor: "center", text(fill: blue)[入口抗封锁：网桥、obfs4 混淆与 ECH])

  boxnode(draw, (0.5, 4.75), (4.6, 7.05),
    small(text(fill: blue)[客户端\ obfs4 / ECH\ 转为随机字节流]),
    bg: blue_bg, c: blue)

  line((4.6, 5.9), (5.5, 5.9), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (5.5, 4.75), (10.3, 7.05),
    small(text(fill: redc)[审查网关 DPI\ 无协议指纹可识别\ 主动探测静默超时]),
    bg: red_bg, c: redc)

  line((10.3, 5.9), (11.2, 5.9), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (11.2, 4.75), (17.1, 7.05),
    small(text(fill: green)[秘密网桥 / CDN 边缘\ 解封装接入匿名网\ 抬高封锁附带代价]),
    bg: green_bg, c: green)

  // 下栏：内容寻址与纠删码抗删除发布
  rect((0, 0), (17.6, 3.9), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 3.48), anchor: "center", text(fill: green)[抗删除发布：默克尔 CID 与纠删码分片])

  boxnode(draw, (0.5, 0.45), (5.2, 2.95),
    small(text(fill: blue)[客户端加密并构树\ 生成 32 B 标识 CID]),
    bg: blue_bg, c: blue)

  line((5.2, 1.7), (6.05, 1.7), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (6.05, 0.45), (11.15, 2.95),
    small(text(fill: orange)[$(k, m)$ 纠删码\ 拆为 $m = 20$ 份密片\ 跨国分散托管 DHT]),
    bg: orange_bg, c: orange)

  line((11.15, 1.7), (12.0, 1.7), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.0, 0.45), (17.1, 2.95),
    small(text(fill: green)[按 CID 拉取重构\ 任意 $k = 8$ 份恢复\ 本地重算树根核验]),
    bg: green_bg, c: green)
})
