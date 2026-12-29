// 5.2.5 过度循环展开越过架构寄存器上限触发栈溢出导致吞吐反转回落。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.80
  let oy = 1.20
  let pw = 14.40
  let ph = 5.40
  let kx(i) = ox + 0.60 + i * ((pw - 1.20) / 6.0)
  let py(g) = oy + (g / 108.0) * ph

  // 仅对宽裕的溢出区绘制背景框，并用虚线标出 k=12 寄存器上限
  rect((kx(4), oy), (ox + pw, oy + ph), fill: bad.lighten(92%), stroke: none)
  line((kx(4), oy), (kx(4), oy + ph), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))

  for (g, lbl) in ((0.0, [$0$]), (24.0, [$24$]), (48.0, [$48$]), (72.0, [$72$]), (96.0, [$96$])) {
    line((ox, py(g)), (ox + pw, py(g)), stroke: 0.55pt + grey.darken(15%))
    content((ox - 0.18, py(g)), anchor: "east", tiny[#lbl])
  }
  line((ox, py(96.0)), (ox + pw, py(96.0)), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"))

  let ks = ([1], [2], [4], [8], [12], [16], [24])
  for (i, kl) in ks.enumerate() {
    line((kx(i), oy), (kx(i), oy - 0.12), stroke: 0.75pt + ink)
    content((kx(i), oy - 0.40), anchor: "center", tiny[#kl])
  }

  line((ox, oy), (ox + pw + 0.30, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.30), stroke: 0.9pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.25), anchor: "center", small[并行累加器路数 $k$（架构可用累加寄存器配额 12 个）])
  content((ox, oy + ph + 0.62), anchor: "west", small[单核实测算力（GFLOP/s，$L = 4$ 拍，双发射）])

  // 八路向量曲线
  let v_pts = (12.0, 24.0, 48.0, 96.0, 96.0, 76.8, 64.0)
  for i in range(6) {
    let col = if i >= 4 { bad } else { okcol }
    line((kx(i), py(v_pts.at(i))), (kx(i + 1), py(v_pts.at(i + 1))), stroke: 1.4pt + col)
  }
  for i in range(7) {
    let col = if i >= 5 { bad } else { okcol }
    circle((kx(i), py(v_pts.at(i))), radius: 0.10, fill: col, stroke: none)
  }

  // 标量曲线
  let s_pts = (1.5, 3.0, 6.0, 12.0, 12.0, 9.6, 8.0)
  for i in range(6) {
    line((kx(i), py(s_pts.at(i))), (kx(i + 1), py(s_pts.at(i + 1))), stroke: 1.15pt + accent)
  }
  for i in range(7) {
    circle((kx(i), py(s_pts.at(i))), radius: 0.08, fill: accent, stroke: none)
  }

  content((kx(1) + 0.30, py(58.0)), anchor: "center", tiny(text(fill: okcol)[延迟爬坡区（八路向量）]))
  content((kx(3), py(96.0) + 0.38), anchor: "center", tiny(text(fill: okcol)[$k_"min" = 8$ 达 96.0 峰值]))
  content(((kx(4) + ox + pw) / 2, py(40.0)), anchor: "center",
    align(center, tiny(text(fill: bad)[栈帧溢出退化区\ 读写 `%rsp` 内存\ 吞吐跌至 64.0])))
  content((kx(3), py(12.0) + 0.40), anchor: "center", tiny(text(fill: accent)[标量峰值 12.0]))
})
