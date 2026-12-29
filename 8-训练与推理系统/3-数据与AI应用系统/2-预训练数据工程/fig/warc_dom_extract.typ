// 8.3.2 WARC 原始网页 DOM 树密度抽取对比 WET 全局去标签
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 顶部原始抓取输入
  rbox(draw, (3.2, 7.1), (14.2, 8.2), [原始网页 HTML 响应流（含导航栏、正文、代码与公式节点）], fill: blue-f, stroke-col: blue-s)

  line((6.2, 7.1), (4.1, 6.2), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((11.2, 7.1), (13.3, 6.2), stroke: 0.9pt + green-s, mark: arr(green-s))

  // 左栏：WET 粗糙全局去标签
  rect((0.0, 0.0), (8.2, 6.2), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((4.1, 5.65), title-txt(orange-s)[WET 全局暴力去标签（信息受损）])

  rbox(draw, (0.5, 3.85), (7.7, 5.05), [无差别剥离全部 HTML 标签], fill: orange-f, stroke-col: orange-s)
  line((4.1, 3.85), (4.1, 3.25), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  rbox(draw, (0.5, 1.85), (7.7, 3.25), [导航菜单与侧边广告混入正文\ 代码缩进坍塌且数学公式破碎], fill: red-f, stroke-col: red-s)
  rbox(draw, (0.5, 0.4), (7.7, 1.45), [退化为低信噪比残缺纯文本], fill: white, stroke-col: orange-s)

  // 右栏：WARC 还原 DOM 树结构化抽取
  rect((9.2, 0.0), (17.4, 6.2), radius: 0.18, fill: gray-f, stroke: 0.8pt + gray-s)
  content((13.3, 5.65), title-txt(green-s)[WARC 解析 DOM 树抽取（结构完好）])

  rbox(draw, (9.7, 3.85), (16.9, 5.05), [核算子树文本标签比与超链接密度], fill: blue-f, stroke-col: blue-s)
  line((11.5, 3.85), (11.5, 3.25), stroke: 0.85pt + red-s, mark: arr(red-s))
  line((15.1, 3.85), (15.1, 3.25), stroke: 0.85pt + green-s, mark: arr(green-s))
  rbox(draw, (9.7, 1.85), (13.2, 3.25), [剪除高链接比\ 导航与页脚块], fill: red-f, stroke-col: red-s)
  rbox(draw, (13.5, 1.85), (16.9, 3.25), [保护 `<pre>` 缩进\ 提取 LaTeX 公式], fill: green-f, stroke-col: green-s)
  line((15.2, 1.85), (15.2, 1.45), stroke: 0.85pt + green-s, mark: arr(green-s))
  rbox(draw, (9.7, 0.4), (16.9, 1.45), [输出保留排版语义的干净正文], fill: green-f, stroke-col: green-s)
})
