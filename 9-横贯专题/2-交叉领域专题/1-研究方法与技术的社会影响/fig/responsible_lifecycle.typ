// 从需求设计到部署监控的负责任系统工程全生命周期
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.1), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.62), anchor: "center", text(fill: accent)[负责任系统工程全生命周期])

  boxnode(draw, (0.35, 3.0), (3.45, 5.9),
    small(text(fill: blue)[1. 需求伦理\ 隐私最小化\ 无障碍目标]),
    bg: blue_bg, c: blue)
  line((3.45, 4.45), (3.8, 4.45), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (3.8, 3.0), (6.9, 5.9),
    small(text(fill: accent)[2. 数据审计\ 数据说明书\ 查代理标签]),
    bg: white, c: accent)
  line((6.9, 4.45), (7.25, 4.45), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (7.25, 3.0), (10.35, 5.9),
    small(text(fill: green)[3. 建模实证\ 公平强基线\ 碳账与混淆]),
    bg: green_bg, c: green)
  line((10.35, 4.45), (10.7, 4.45), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (10.7, 3.0), (13.8, 5.9),
    small(text(fill: orange)[4. 红队发布\ 完整模型卡\ 双用途压测]),
    bg: orange_bg, c: orange)
  line((13.8, 4.45), (14.15, 4.45), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (14.15, 3.0), (17.25, 5.9),
    small(text(fill: redc)[5. 部署追责\ 漂移与日志\ 人工复核口]),
    bg: red_bg, c: redc)

  line((15.7, 3.0), (15.7, 1.45), (1.9, 1.45), (1.9, 3.0), stroke: 0.9pt + slate, mark: arrow(slate))
  boxnode(draw, (4.3, 0.45), (13.3, 2.05),
    small(text(fill: ink)[上线反馈与事后审计闭环\ 误伤、漂移与能耗反弹回流设计迭代]),
    bg: white, c: slate)
})
