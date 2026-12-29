#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 5.3), (7.4, 6.9), [
    隔离容器与数据库初态快照 $s_0$ \
    #small[真实代码库、网页或桌面环境]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (0.0, 3.0), (7.4, 4.6), [
    多轮开放轨迹自由交互探索 \
    #small[不限制等价合法的中间路径]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (0.0, 0.7), (7.4, 2.3), [
    确定性脚本核验终态环境 $s_T$ \
    #small[隐藏单测全过且数据库零误伤]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((3.7, 5.3), (3.7, 4.6), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((3.7, 3.0), (3.7, 2.3), stroke: 1.0pt + c_grn, mark: arrow(c_grn))

  let ox = 9.6
  let oy = 1.1
  let pw = 7.6
  let ph = 5.4

  rect((ox, oy), (ox + pw, oy + ph), fill: bg_gry, stroke: 0.6pt + c_gry)
  line((ox, oy + ph * 0.5), (ox + pw, oy + ph * 0.5), stroke: (paint: c_gry.lighten(45%), thickness: 0.5pt, dash: "dotted"))
  line((ox, oy), (ox + pw + 0.25, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.25), stroke: 0.9pt + ink, mark: arrow(ink))

  content((ox + pw / 2, oy - 0.65), small[连续独立试验次数 $k$（单次 $p = 0.80$）])
  content((ox - 0.65, oy), small[0%])
  content((ox - 0.65, oy + ph * 0.5), small[50%])
  content((ox - 0.75, oy + ph), small[100%])

  for k in (1, 3, 5, 8) {
    let kx = ox + ((k - 1.0) / 7.0) * pw
    line((kx, oy), (kx, oy - 0.12), stroke: 0.7pt + ink)
    content((kx, oy - 0.35), small[#str(k)])
  }

  let pts_at = range(1, 9).map(k => (ox + ((k - 1.0) / 7.0) * pw, oy + (1.0 - calc.pow(0.20, k)) * ph))
  let pts_hat = range(1, 9).map(k => (ox + ((k - 1.0) / 7.0) * pw, oy + calc.pow(0.80, k) * ph))

  line(..pts_at, stroke: 1.5pt + c_blue)
  line(..pts_hat, stroke: 1.5pt + c_org)

  let x5 = ox + (4.0 / 7.0) * pw
  circle((x5, oy + (1.0 - calc.pow(0.20, 5)) * ph), radius: 0.09, fill: c_blue, stroke: none)
  circle((x5, oy + calc.pow(0.80, 5) * ph), radius: 0.09, fill: c_org, stroke: none)

  content((ox + 4.8, oy + 4.85), small(text(fill: c_blue)[离线探索 pass\@5 达 99.97%]))
  content((ox + 4.8, oy + 1.45), small(text(fill: c_org)[生产稳健 pass^5 仅 32.77%]))
})
