#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 5.2), (4.6, 7.2), [
    轨迹上下文历史 \
    #small[前缀与历轮观察 $h_t$]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (5.6, 5.2), (11.6, 7.2), [
    策略大模型闭环推理 \
    #small[思考 $z_t$ 与文法约束解码 $a_t$]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (12.6, 5.2), (17.4, 7.2), [
    工具目录按需检索 \
    #small[动态召回 JSON Schema]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (12.2, 1.4), (17.4, 3.4), [
    分级策略与幂等网关 \
    #small[模式校验、审批与幂等键]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (6.0, 1.4), (11.2, 3.4), [
    隔离容器与微虚拟机沙箱 \
    #small[最小权限执行与超时熔断]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (0.0, 1.4), (5.0, 3.4), [
    结构化观察与错误回传 \
    #small[正常输出或报错码自愈]
  ], stroke_c: c_blue, fill_c: bg_blue)

  line((4.6, 6.2), (5.6, 6.2), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((12.6, 6.2), (11.6, 6.2), stroke: 1.0pt + c_gry, mark: arrow(c_gry))
  line((9.8, 5.2), (9.8, 4.3), (14.8, 4.3), (14.8, 3.4), stroke: 1.0pt + c_org, mark: arrow(c_org))
  content((12.3, 4.65), small(text(fill: c_org)[结构化工具调用]))

  line((12.2, 2.4), (11.2, 2.4), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((6.0, 2.4), (5.0, 2.4), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((2.3, 3.4), (2.3, 5.2), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  content((3.55, 4.3), small(text(fill: c_blue)[追加观察 $o_t$]))
})
