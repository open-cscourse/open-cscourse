#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.4
  let oy = 1.1
  let pw = 8.4
  let ph = 5.4

  rect((ox, oy), (ox + pw, oy + ph), fill: bg_gry, stroke: 0.6pt + c_gry)
  for g in (0.25, 0.50, 0.75) {
    line((ox, oy + ph * g), (ox + pw, oy + ph * g), stroke: (paint: c_gry.lighten(45%), thickness: 0.5pt, dash: "dotted"))
  }
  line((ox, oy), (ox + pw + 0.2, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.25), stroke: 0.9pt + ink, mark: arrow(ink))

  content((ox + pw / 2, oy - 0.65), small[串联决策步数 $T$（单步基础成功率 $p = 0.95$）])
  content((ox - 0.65, oy), small[0%])
  content((ox - 0.65, oy + ph * 0.5), small[50%])
  content((ox - 0.75, oy + ph), small[100%])
  for t in (0, 10, 20, 30, 40, 50) {
    let tx = ox + (t / 50.0) * pw
    line((tx, oy), (tx, oy - 0.12), stroke: 0.7pt + ink)
    content((tx, oy - 0.35), small[#str(t)])
  }

  let pts_open = range(0, 51, step: 2).map(t => (ox + (t / 50.0) * pw, oy + calc.pow(0.95, t) * ph))
  let peff_r90 = 0.95 * (1.0 - calc.pow(0.045, 3)) / (1.0 - 0.045)
  let pts_r90 = range(0, 51, step: 2).map(t => (ox + (t / 50.0) * pw, oy + calc.pow(peff_r90, t) * ph))
  let peff_m3 = 1.0 - calc.pow(0.05, 3)
  let pts_m3 = range(0, 51, step: 2).map(t => (ox + (t / 50.0) * pw, oy + calc.pow(peff_m3, t) * ph))

  line(..pts_m3, stroke: 1.5pt + c_grn)
  line(..pts_r90, stroke: 1.35pt + c_blue)
  line(..pts_open, stroke: (paint: c_org, thickness: 1.5pt, dash: "dashed"))

  let x30 = ox + (30.0 / 50.0) * pw
  circle((x30, oy + calc.pow(peff_m3, 30) * ph), radius: 0.09, fill: c_grn, stroke: none)
  circle((x30, oy + calc.pow(peff_r90, 30) * ph), radius: 0.09, fill: c_blue, stroke: none)
  circle((x30, oy + calc.pow(0.95, 30) * ph), radius: 0.09, fill: c_org, stroke: none)

  content((ox + 5.7, oy + 5.05), small(text(fill: c_grn)[完备验证重试 $m=3$ 达 99.6%]))
  content((ox + 5.8, oy + 4.15), small(text(fill: c_blue)[90% 检出率 $m=3$ 达 85.2%]))
  content((ox + 5.4, oy + 1.55), small(text(fill: c_org)[无验证开环级联仅 21.5%]))

  card(draw, (11.0, 5.1), (16.4, 6.6), [
    第 $t$ 步候选动作生成 \
    #small[代码补丁或查询语句]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (11.0, 2.9), (16.4, 4.4), [
    廉价确定性单步验证器 \
    #small[语法树、类型与沙箱单测]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (11.0, 0.7), (16.4, 2.2), [
    通过门禁推进至第 $t+1$ 步 \
    #small[阻断错误状态污染上下文]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((13.7, 5.1), (13.7, 4.4), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((13.7, 2.9), (13.7, 2.2), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((16.4, 3.65), (17.3, 3.65), (17.3, 5.85), (16.4, 5.85), stroke: 1.0pt + c_org, mark: arrow(c_org))
})
