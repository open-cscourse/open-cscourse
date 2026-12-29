// 长上下文“中间迷失”U 型注意力召回曲线与首尾锚定排布
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  // 坐标轴 (x: 1.8 .. 16.2, y: 1.8 .. 6.2)
  line((1.8, 1.8), (16.6, 1.8), stroke: 0.9pt + slate-s, mark: arr(slate-s))
  line((1.8, 1.8), (1.8, 6.5), stroke: 0.9pt + slate-s, mark: arr(slate-s))

  content((0.8, 6.1), anchor: "center", sub[提取\ 准确率])
  content((1.2, 5.6), anchor: "east", sub[90%])
  content((1.2, 3.0), anchor: "east", sub[60%])
  line((1.65, 5.6), (1.95, 5.6), stroke: 0.7pt + slate-s)
  line((1.65, 3.0), (1.95, 3.0), stroke: 0.7pt + slate-s)

  // U 型注意力召回曲线
  bezier((2.3, 5.7), (9.0, 2.9), (4.6, 3.2), (6.8, 2.9), stroke: 1.5pt + orange-s)
  bezier((9.0, 2.9), (15.7, 5.8), (11.2, 2.9), (13.4, 3.3), stroke: 1.5pt + blue-s)

  circle((2.3, 5.7), radius: 0.13, fill: green-s, stroke: none)
  circle((9.0, 2.9), radius: 0.13, fill: orange-s, stroke: none)
  circle((15.7, 5.8), radius: 0.13, fill: blue-s, stroke: none)

  // 三个区域说明框
  card(draw, (2.5, 4.7), (7.1, 6.1), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [窗口首部（首因高敏区）])\
    #sub[放置核心系统指令与安全准则]
  ])

  card(draw, (6.4, 3.3), (11.6, 4.6), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [窗口中段（召回凹陷区）])\
    #sub[准确率跌 15 至 30 个百分点]
  ])

  card(draw, (11.2, 4.7), (16.4, 6.1), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [窗口尾部（近因高敏区）])\
    #sub[紧贴提问锚定最高分精排证据]
  ])

  // 横轴下方上下文槽位示意条
  card(draw, (1.8, 0.1), (6.4, 1.3), fill-c: green-f, stroke-c: green-s, [
    #sub[0% 首部 静态系统契约]
  ])
  card(draw, (6.7, 0.1), (11.5, 1.3), fill-c: slate-f, stroke-c: slate-s, [
    #sub[50% 中段 历史摘要与背景]
  ])
  card(draw, (11.8, 0.1), (16.6, 1.3), fill-c: blue-f, stroke-c: blue-s, [
    #sub[100% 尾部 证据与提问]
  ])
})
