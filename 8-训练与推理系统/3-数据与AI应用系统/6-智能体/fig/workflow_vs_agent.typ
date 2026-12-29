#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  content((4.2, 7.9), text(weight: "bold", fill: c_blue)[代码驱动的确定性工作流])
  rect((0.0, 0.2), (8.4, 7.4), radius: 0.18, fill: bg_gry, stroke: (paint: c_blue, thickness: 0.85pt, dash: "dashed"))

  card(draw, (1.8, 5.6), (6.6, 7.0), [
    意图分类路由 \
    #small[代码预设固定分支]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (0.4, 3.2), (4.0, 4.7), [
    并行工序甲 \
    #small[受限提示变换]
  ], stroke_c: c_blue, fill_c: white)

  card(draw, (4.4, 3.2), (8.0, 4.7), [
    并行工序乙 \
    #small[专用只读检索]
  ], stroke_c: c_blue, fill_c: white)

  card(draw, (1.2, 0.7), (7.2, 2.2), [
    门禁校验与扇入聚合 \
    #small[延迟可预测，故障易定位]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((3.4, 5.6), (2.2, 4.7), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  line((5.0, 5.6), (6.2, 4.7), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  line((2.2, 3.2), (3.4, 2.2), stroke: 0.9pt + c_grn, mark: arrow(c_grn))
  line((6.2, 3.2), (5.0, 2.2), stroke: 0.9pt + c_grn, mark: arrow(c_grn))

  content((13.4, 7.9), text(weight: "bold", fill: c_org)[模型驱动的自主智能体])
  rect((9.2, 0.2), (17.6, 7.4), radius: 0.18, fill: bg_gry, stroke: (paint: c_org, thickness: 0.85pt, dash: "dashed"))

  card(draw, (10.4, 5.5), (16.4, 7.0), [
    策略模型动态规划 \
    #small[按实时观察自主选动作]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (10.4, 3.1), (16.4, 4.6), [
    开放环境沙箱探测 \
    #small[返回未知报错与新线索]
  ], stroke_c: c_gry, fill_c: white)

  card(draw, (10.4, 0.7), (16.4, 2.2), [
    目标达成或熔断退出 \
    #small[适配步数未知的探索任务]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((12.4, 5.5), (12.4, 4.6), stroke: 0.95pt + c_org, mark: arrow(c_org))
  line((14.4, 4.6), (14.4, 5.5), stroke: 0.95pt + c_blue, mark: arrow(c_blue))
  line((13.4, 3.1), (13.4, 2.2), stroke: 0.95pt + c_grn, mark: arrow(c_grn))
})
