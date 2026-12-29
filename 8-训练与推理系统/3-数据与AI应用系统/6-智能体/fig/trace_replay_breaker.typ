#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.2, 5.6), (8.2, 7.3), [
    全链路结构化轨迹跨度树 \
    #small[记录前缀哈希、思考链、延迟与账单]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (9.4, 5.6), (17.4, 7.3), [
    确定性工具桩录制与回放架 \
    #small[按规范化签名冻结响应以复现坏例]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (2.8, 3.2), (14.8, 4.7), [
    宿主智能体受控运行时闭环（ReActRuntime）
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (0.0, 0.5), (5.4, 2.2), [
    轮数与预算上限熔断 \
    #small[超限即归档防耗尽配额]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (6.1, 0.5), (11.5, 2.2), [
    重复动作指纹熔断 \
    #small[拦截相同参数死循环]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (12.2, 0.5), (17.6, 2.2), [
    不可信观察定界隔离 \
    #small[阻断外部间接提示注入]
  ], stroke_c: c_org, fill_c: bg_org)

  line((5.6, 4.7), (4.2, 5.6), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((13.4, 5.6), (12.0, 4.7), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((5.2, 3.2), (2.7, 2.2), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((8.8, 3.2), (8.8, 2.2), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((12.4, 3.2), (14.9, 2.2), stroke: 1.0pt + c_org, mark: arrow(c_org))
})
