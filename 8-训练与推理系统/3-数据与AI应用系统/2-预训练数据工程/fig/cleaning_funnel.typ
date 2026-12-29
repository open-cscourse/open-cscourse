// 8.3.2 前轻后重五级清洗漏斗与累计字节留存率
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  content((5.3, 8.18), title-txt(blue-s)[前轻后重算子与累计留存])
  content((14.3, 8.18), title-txt(orange-s)[本级剥离噪声])

  rbox(draw, (0.0, 6.75), (10.6, 7.75), [原始 WARC 多源归档\ 基准 100%（数百 TB）], fill: gray-f, stroke-col: gray-s)
  rbox(draw, (11.3, 6.75), (17.3, 7.75), [错误响应与损坏字节流], fill: orange-f, stroke-col: orange-s)
  line((5.3, 6.75), (5.3, 6.43), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  rbox(draw, (0.45, 5.43), (10.15, 6.43), [DOM 密度正文抽取\ 留存 32% 至 38%], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (11.3, 5.43), (17.3, 6.43), [HTML 外壳与导航样板], fill: orange-f, stroke-col: orange-s)
  line((5.3, 5.43), (5.3, 5.11), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  rbox(draw, (0.9, 4.11), (9.7, 5.11), [URL 黑名单与语种分流\ 留存 18% 至 22%], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (11.3, 4.11), (17.3, 5.11), [恶意域名与混杂语种], fill: orange-f, stroke-col: orange-s)
  line((5.3, 4.11), (5.3, 3.79), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  rbox(draw, (1.35, 2.79), (9.25, 3.79), [启发式统计阈值筛查\ 留存 11% 至 14%], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (11.3, 2.79), (17.3, 3.79), [SEO 词表农场与重复行], fill: orange-f, stroke-col: orange-s)
  line((5.3, 2.79), (5.3, 2.47), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  rbox(draw, (1.8, 1.47), (8.8, 2.47), [全局去重与评测去污染\ 留存 4.0% 至 5.5%], fill: green-f, stroke-col: green-s)
  rbox(draw, (11.3, 1.47), (17.3, 2.47), [转载副本与泄露原题], fill: red-f, stroke-col: red-s)
  line((5.3, 1.47), (5.3, 1.15), stroke: 0.85pt + green-s, mark: arr(green-s))

  rbox(draw, (2.25, 0.15), (8.35, 1.15), [多元种子模型精筛\ 终留 2.5% 至 3.5%], fill: green-f, stroke-col: green-s)
  rbox(draw, (11.3, 0.15), (17.3, 1.15), [语义空洞的拼凑软文], fill: red-f, stroke-col: red-s)

  for y in (7.25, 5.93, 4.61, 3.29, 1.97, 0.65) {
    line((10.65, y), (11.3, y), stroke: (paint: orange-s, thickness: 0.75pt, dash: "dashed"), mark: arr(orange-s))
  }
})
