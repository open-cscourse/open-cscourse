#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.9), (4.0, 4.7), [
    本地正则脱敏 \
    #small[PII 替换可逆占位符]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (5.0, 4.05), (10.6, 5.65), [
    异步输入安全护栏 \
    #small[越狱与注入检测 25 ms]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (5.0, 2.0), (10.6, 3.6), [
    主模型投机预填充 \
    #small[并发计算首词元键值块]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (11.6, 2.9), (17.8, 4.7), [
    流式门控与高危写审批 \
    #small[取最大耗时放行，写操作待批]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (2.2, 0.15), (15.6, 1.55), [
    线上隐式反馈数据飞轮 \
    #small[追踪 30 分钟远期留存率与编辑差异，回流后训练与黄金回归集]
  ], stroke_c: c_blue, fill_c: bg_blue)

  line((4.0, 4.2), (4.5, 4.2), (4.5, 4.85), (5.0, 4.85), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((4.0, 3.4), (4.5, 3.4), (4.5, 2.8), (5.0, 2.8), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((10.6, 4.85), (11.1, 4.85), (11.1, 4.2), (11.6, 4.2), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((10.6, 2.8), (11.1, 2.8), (11.1, 3.4), (11.6, 3.4), stroke: 1.0pt + c_blue, mark: arrow(c_blue))

  line((14.7, 2.9), (14.7, 1.55), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((7.8, 1.55), (7.8, 2.0), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
})
