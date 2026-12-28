// 3.6.6 CMOS 近阈值最低每操作能量点（MEP）曲线与低电压 SRAM 稳健设计图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.95] CMOS 电压缩放与近阈值最低每操作能量点 MEP
  rect((0, 0), (6.95, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.47, 6.04), anchor: "center", [*近阈值计算与最低每操作能量点*])

  rect((0.24, 1.56), (6.71, 5.68), radius: 0.08, fill: white, stroke: 0.75pt + ink.lighten(20%))

  // 坐标系原点 (1.10, 2.22)，X 轴 VDD [0.28, 0.92] -> 宽 5.10 cm，Y 轴 Energy [0, 110] pJ -> 高 2.92 cm
  let x0 = 1.10
  let y0 = 2.22
  let map_pt(v, e) = (x0 + (v - 0.28) / 0.64 * 5.10, y0 + e / 110.0 * 2.92)

  line((x0, y0), (x0 + 5.30, y0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y0 + 3.12), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + 2.65, 1.72), anchor: "center", tiny[供电电压 $V_"DD"$（`V`）])
  content((x0 - 0.34, y0 + 3.14), anchor: "center", tiny[`pJ`])

  for (v, lbl) in ((0.30, [`0.3`]), (0.40, [`0.4`]), (0.60, [`0.6`]), (0.90, [`0.9`])) {
    let px = map_pt(v, 0).at(0)
    line((px, y0 - 0.06), (px, y0 + 0.06), stroke: 0.65pt + ink)
    content((px, y0 - 0.22), anchor: "center", tiny(lbl))
  }
  for (e, lbl) in ((25, [`25`]), (50, [`50`]), (100, [`100`])) {
    let py = map_pt(0.28, e).at(1)
    line((x0 - 0.06, py), (x0 + 0.06, py), stroke: 0.65pt + ink)
    content((x0 - 0.34, py), anchor: "center", tiny(lbl))
  }

  // Vth = 0.35 V 阈值竖虚线
  let x_vth = map_pt(0.35, 0).at(0)
  line((x_vth, y0), (x_vth, y0 + 2.76), stroke: (paint: ink.lighten(35%), thickness: 0.65pt, dash: "dotted"))
  content((x_vth + 0.06, y0 + 2.94), anchor: "west", tiny[$V_"th"=0.35$])

  // 动态能量曲线 Edyn
  line(
    map_pt(0.30, 10.80), map_pt(0.35, 14.70), map_pt(0.40, 19.20),
    map_pt(0.45, 24.30), map_pt(0.50, 30.00), map_pt(0.60, 43.20),
    map_pt(0.75, 67.50), map_pt(0.90, 97.20),
    stroke: (paint: accent, thickness: 1.05pt, dash: "dashed"),
  )
  content(map_pt(0.76, 50.0), anchor: "west", tiny(text(fill: accent)[$E_"dyn"$]))

  // 静态漏电积分曲线 Eleak
  line(
    map_pt(0.30, 39.88), map_pt(0.35, 13.86), map_pt(0.40, 6.75),
    map_pt(0.45, 4.58), map_pt(0.50, 3.82), map_pt(0.60, 3.55),
    map_pt(0.75, 4.20), map_pt(0.90, 5.58),
    stroke: (paint: warn, thickness: 1.05pt, dash: "dashed"),
  )
  content(map_pt(0.47, 11.5), anchor: "west", tiny(text(fill: warn)[$E_"leak"$ 漏电]))

  // 总能量 U 形实线 Etotal
  line(
    map_pt(0.30, 50.68), map_pt(0.35, 28.56), map_pt(0.40, 25.95),
    map_pt(0.45, 28.88), map_pt(0.50, 33.82), map_pt(0.60, 46.75),
    map_pt(0.75, 71.70), map_pt(0.90, 102.78),
    stroke: 1.45pt + okcol,
  )
  let p_mep = map_pt(0.40, 25.95)
  circle(p_mep, radius: 0.10, fill: okcol, stroke: 0.8pt + white)
  line((p_mep.at(0), p_mep.at(1) + 0.12), (p_mep.at(0) + 0.05, p_mep.at(1) + 1.18), stroke: 0.65pt + okcol)
  content((p_mep.at(0) - 0.18, p_mep.at(1) + 1.34), anchor: "west",
    tiny(text(fill: okcol)[*`MEP`（`0.40 V`, `25.95 pJ`）*]))

  unit(draw, (0.24, 0.20), (6.71, 1.38),
    align(center)[#small[*近阈值区达最低能量点，入亚阈值区漏电反超*]\
      #v(1pt)
      #tiny[`0.40 V` 比 `0.90 V` 省能 `74.8%`，过低压使漏电积分暴涨]],
    bg: white, c: okcol)

  // 右栏 [7.25, 14.15] 工艺涨落敏感性与低电压 SRAM 稳健设计
  rect((7.25, 0), (14.15, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.70, 6.04), anchor: "center", [*近阈值涨落与低电压 SRAM 破局*])

  unit(draw, (7.49, 4.26), (13.91, 5.68),
    align(center)[#small[*挑战一 随机掺杂涨落（`RDF`）放大延迟离散*]\
      #v(2pt)
      #tiny[近阈值过驱动 $V_"DD" - V_"th"$ 仅数十至百毫伏，驱动电流对\
      $V_"th"$ 漂移呈指数敏感，门延迟标准差扩大 `5` 至 `10` 倍]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.49, 2.66), (13.91, 4.08),
    align(center)[#small[*挑战二 `6T SRAM` 读写矛盾与噪声容限坍塌*]\
      #v(1pt)
      #tiny[读防破坏需下拉强于访问管，写需访问强于上拉管\
      低压下静态噪声容限（`SNM`）萎缩并形成 $V_"min"$ 墙]],
    bg: white, c: ink)

  unit(draw, (7.49, 0.20), (10.56, 2.46),
    align(center)[#small[*`8T` 读写分离单元*]\
      #v(3pt)
      #tiny[增设 `2` 颗独立读缓冲管\
      与专用读字线、读位线\
      读电流彻底隔离存储点\
      消除低压读破坏干扰]],
    new: true)

  unit(draw, (10.84, 0.20), (13.91, 2.46),
    align(center)[#small[*`6T` 读写辅助电路*]\
      #v(3pt)
      #tiny[读周期施*字线降压*削弱\
      访问管以防止读翻转\
      写周期施*负位线*耦合或\
      降阵列电源助写成功]],
    bg: okcol.lighten(91%), c: okcol)
})
