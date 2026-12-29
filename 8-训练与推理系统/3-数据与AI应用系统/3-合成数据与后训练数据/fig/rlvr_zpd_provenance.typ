#import "common.typ": *
#show: fig_page

#canvas(length: 0.78cm, {
  import draw: *

  // Top band: RLVR Zone of Proximal Development difficulty filtering
  content((0.0, 6.65), anchor: "west", text(weight: "bold", fill: grn_s)[RLVR 离线试探筛题：保留非零优势方差难度窗口])

  cbox(draw, (0.0, 4.35), (5.0, 6.05), org_s, org_f, [
    *超纲或脏题*\
    #text(size: 7.4pt)[$hat(p) = 0$，方差为 0\ 剔除零梯度题]
  ])

  cbox(draw, (5.35, 4.35), (12.4, 6.05), grn_s, grn_f, [
    *最近发展区可学题库*\
    #text(size: 7.4pt)[$hat(p) in [0.125, 0.875]$，方差 $hat(p)(1-hat(p))$ 高\ 禁选择题并配隐藏单测]
  ])

  cbox(draw, (12.75, 4.35), (17.75, 6.05), gry_s, gry_f, [
    *基础送分题*\
    #text(size: 7.4pt)[$hat(p) = 1$，方差为 0\ 剔除零梯度题]
  ])

  line((0.0, 3.85), (17.75, 3.85), stroke: 0.85pt + ink, mark: arr(ink))
  content((8.88, 3.42), text(size: 7.4pt)[离线 $k$ 次试探通过率 $hat(p) = c / k$（由 0.0 至 1.0）])

  // Bottom band: Full-lifecycle DAG data provenance & decontamination gate
  content((0.0, 2.55), anchor: "west", text(weight: "bold", fill: blue_s)[全生命周期 DAG 数据血缘与评测去污门禁])

  cbox(draw, (0.0, 0.45), (4.0, 2.00), blue_s, blue_f, [
    *源 URI 与协议*\
    #text(size: 7.4pt)[许可证白名单]
  ])
  line((4.0, 1.22), (4.55, 1.22), stroke: 0.9pt + blue_s, mark: arr(blue_s))

  cbox(draw, (4.6, 0.45), (8.8, 2.00), blue_s, blue_f, [
    *模型与提示哈希*\
    #text(size: 7.4pt)[SHA-256 精准回滚]
  ])
  line((8.8, 1.22), (9.35, 1.22), stroke: 0.9pt + blue_s, mark: arr(blue_s))

  cbox(draw, (9.4, 0.45), (13.2, 2.00), blue_s, blue_f, [
    *验证镜像版本*\
    #text(size: 7.4pt)[核验日志存证]
  ])
  line((13.2, 1.22), (13.75, 1.22), stroke: 0.9pt + grn_s, mark: arr(grn_s))

  cbox(draw, (13.8, 0.45), (17.75, 2.00), grn_s, grn_f, [
    *评测集去污*\
    #text(size: 7.4pt)[13-gram 与向量拦截]
  ])
})
