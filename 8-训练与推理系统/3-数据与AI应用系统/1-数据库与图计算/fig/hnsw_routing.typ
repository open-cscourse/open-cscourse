#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 第 2 层
  rect((0.0, 5.8), (16.8, 7.5), radius: 0.16, fill: gray-f, stroke: 0.8pt + gray-s)
  content((2.6, 6.65), title-txt(blue-s)[第 2 层（稀疏长程边）])
  rbox(draw, (5.4, 6.1), (7.7, 7.2), [顶层入口], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (11.2, 6.1), (13.7, 7.2), [长程跳点], fill: blue-f, stroke-col: blue-s)
  line((7.7, 6.65), (11.2, 6.65), stroke: 1.1pt + blue-s, mark: arr(blue-s))

  // 第 1 层
  rect((0.0, 3.5), (16.8, 5.2), radius: 0.16, fill: gray-f, stroke: 0.8pt + gray-s)
  content((2.6, 4.35), title-txt(blue-s)[第 1 层（中程跳表边）])
  rbox(draw, (5.4, 3.8), (7.7, 4.9), [候选节点], fill: white, stroke-col: gray-s)
  rbox(draw, (11.2, 3.8), (13.7, 4.9), [下沉锚点], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (14.2, 3.8), (16.4, 4.9), [目标邻域], fill: blue-f, stroke-col: blue-s)
  line((12.45, 6.1), (12.45, 4.9), stroke: (paint: blue-s, thickness: 0.9pt, dash: "dashed"), mark: arr(blue-s))
  line((13.7, 4.35), (14.2, 4.35), stroke: 1.1pt + blue-s, mark: arr(blue-s))

  // 第 0 层
  rect((0.0, 0.0), (16.8, 2.9), radius: 0.16, fill: gray-f, stroke: 0.8pt + gray-s)
  content((3.1, 2.4), title-txt(green-s)[第 0 层（全量近邻图与位图过滤）])
  rbox(draw, (0.4, 0.35), (5.5, 1.85), [束搜索优先队列\ 队列宽度 `efSearch`], fill: white, stroke-col: gray-s)
  rbox(draw, (6.0, 0.35), (11.1, 1.85), [位图禁入桥接点\ 允许借道不入结果], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (11.6, 0.35), (16.4, 1.85), [位图合法近邻点\ 纳入最终 Top-$K$], fill: green-f, stroke-col: green-s)

  line((15.3, 3.8), (14.3, 1.85), stroke: (paint: green-s, thickness: 0.95pt, dash: "dashed"), mark: arr(green-s))
  line((11.1, 1.1), (11.6, 1.1), stroke: 1.0pt + green-s, mark: arr(green-s))
})
