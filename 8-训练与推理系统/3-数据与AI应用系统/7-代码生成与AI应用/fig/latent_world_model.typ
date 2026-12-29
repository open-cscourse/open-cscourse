#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 1.85), (4.6, 4.35), [
    多模态观测编码 \
    #small[$z_t = E_phi (o_t)$] \
    #small[滤除无关像素纹理]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (5.8, 4.25), (11.8, 5.8), [
    候选轨迹 A 贪心直线 \
    #small[预测闯入危险区，风险剪枝]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (5.8, 2.3), (11.8, 3.85), [
    潜空间状态转移预测 \
    #small[$\hat{z}_{t+1} = \hat{f}(z_t, a_t)$]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (5.8, 0.35), (11.8, 1.9), [
    候选轨迹 B 侧向绕障 \
    #small[潜状态递推零风险，代价最小]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (13.0, 1.85), (17.8, 4.35), [
    滚动执行首步动作 \
    #small[下发最优首步 $a_t^*$] \
    #small[新观测到达后重规划]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((4.6, 3.6), (5.2, 3.6), (5.2, 5.02), (5.8, 5.02), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((4.6, 3.08), (5.8, 3.08), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((4.6, 2.55), (5.2, 2.55), (5.2, 1.12), (5.8, 1.12), stroke: 1.0pt + c_grn, mark: arrow(c_grn))

  line((11.8, 1.12), (12.4, 1.12), (12.4, 3.1), (13.0, 3.1), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
})
