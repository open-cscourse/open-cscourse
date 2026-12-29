#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：传统边切分
  rect((0.0, 0.0), (8.0, 7.3), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((4.0, 6.75), title-txt(orange-s)[传统边切分（按顶点分机）])

  rbox(draw, (0.45, 4.85), (7.55, 6.0), [节点 1 独占百万度超级枢纽顶点], fill: red-f, stroke-col: red-s)
  rbox(draw, (0.45, 2.55), (2.65, 3.65), [节点 2], fill: white, stroke-col: gray-s)
  rbox(draw, (2.9, 2.55), (5.1, 3.65), [节点 3], fill: white, stroke-col: gray-s)
  rbox(draw, (5.35, 2.55), (7.55, 3.65), [节点 4], fill: white, stroke-col: gray-s)

  line((1.55, 3.65), (2.8, 4.85), stroke: 1.0pt + red-s, mark: arr(red-s))
  line((4.0, 3.65), (4.0, 4.85), stroke: 1.0pt + red-s, mark: arr(red-s))
  line((6.45, 3.65), (5.2, 4.85), stroke: 1.0pt + red-s, mark: arr(red-s))

  rbox(draw, (0.45, 0.45), (7.55, 1.85), [单机独自扫两百万边沦为慢节点\ 跨机切边产生百余万条网络消息], fill: orange-f, stroke-col: orange-s)

  // 右栏：顶点切分与 GAS
  rect((8.8, 0.0), (17.2, 7.3), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((13.0, 6.75), title-txt(green-s)[顶点切分与 GAS（按边分机）])

  rbox(draw, (9.25, 4.85), (16.75, 6.0), [节点 1 主顶点 Apply 汇总并广播标量], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.25, 2.55), (11.6, 3.65), [镜像 2\ Gather], fill: green-f, stroke-col: green-s)
  rbox(draw, (11.82, 2.55), (14.18, 3.65), [镜像 3\ Gather], fill: green-f, stroke-col: green-s)
  rbox(draw, (14.4, 2.55), (16.75, 3.65), [镜像 4\ Gather], fill: green-f, stroke-col: green-s)

  line((10.42, 3.65), (11.6, 4.85), stroke: 0.95pt + green-s, mark: arr(green-s))
  line((13.0, 3.65), (13.0, 4.85), stroke: 0.95pt + green-s, mark: arr(green-s))
  line((15.58, 3.65), (14.4, 4.85), stroke: 0.95pt + green-s, mark: arr(green-s))

  rbox(draw, (9.25, 0.45), (16.75, 1.85), [边负载均摊至 $P$ 机并行归约\ 跨机通信封顶仅 $2(P - 1)$ 条标量], fill: green-f, stroke-col: green-s)
})
