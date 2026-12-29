#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.1), (4.6, 4.5), [
    统一模型网关 \
    #small[词元令牌桶预扣减] \
    #small[跨池健康探测与熔断]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (6.0, 4.55), (12.2, 6.1), [
    第 1 级 语义向量缓存 \
    #small[命中 25%，耗时 12 ms]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (6.0, 2.55), (12.2, 4.1), [
    第 2 级 轻量小模型池 \
    #small[直答 45%，耗时 130 ms]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (6.0, 0.3), (12.2, 1.85), [
    第 3 级 旗舰大模型池 \
    #small[承载 30%，挂载检索与工具]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (13.4, 1.75), (17.8, 4.85), [
    级联帕累托收益 \
    #small[准确率 98.0%] \
    #small[均延 319.8 ms] \
    #small[成本降 67.5%]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((4.6, 3.85), (5.3, 3.85), (5.3, 5.32), (6.0, 5.32), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((4.6, 3.32), (6.0, 3.32), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((4.6, 2.75), (5.3, 2.75), (5.3, 1.08), (6.0, 1.08), stroke: 1.0pt + c_org, mark: arrow(c_org))

  line((9.1, 2.55), (9.1, 1.85), stroke: 1.0pt + c_org, mark: arrow(c_org))
  content((10.8, 2.2), small(text(fill: c_org)[5% 低置信回退]))

  line((12.2, 5.32), (12.8, 5.32), (12.8, 4.0), (13.4, 4.0), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((12.2, 3.32), (13.4, 3.32), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((12.2, 1.08), (12.8, 1.08), (12.8, 2.6), (13.4, 2.6), stroke: 1.0pt + c_org, mark: arrow(c_org))
})
