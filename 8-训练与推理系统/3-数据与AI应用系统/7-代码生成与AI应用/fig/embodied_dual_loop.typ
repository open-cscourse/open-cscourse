#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 4.2), (5.4, 6.3), [
    慢系统 高层 VLA 规划 \
    #small[1 至 5 Hz 语义理解与拆解]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (6.4, 4.2), (12.2, 6.3), [
    快系统 机载边缘 SoC \
    #small[200 Hz 扩散策略与实时伺服]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (13.2, 4.2), (17.8, 6.3), [
    物理本体与传感器 \
    #small[编码器、力矩与深度点云]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (0.0, 0.6), (8.5, 2.8), [
    云端 2 Hz 串行直控（突破安全包线） \
    #small[反应 0.65 s，盲行 0.975 m，总停 1.163 m > 0.40 m]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (9.3, 0.6), (17.8, 2.8), [
    机载 200 Hz 实时回路（安全刹停） \
    #small[反应 5 ms，盲行 0.0075 m，总停 0.195 m < 0.40 m]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((5.4, 5.25), (6.4, 5.25), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((12.2, 5.55), (13.2, 5.55), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((13.2, 4.95), (12.2, 4.95), stroke: 1.0pt + c_gry, mark: arrow(c_gry))
  line((9.3, 4.2), (9.3, 3.5), (13.55, 3.5), (13.55, 2.8), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
})
