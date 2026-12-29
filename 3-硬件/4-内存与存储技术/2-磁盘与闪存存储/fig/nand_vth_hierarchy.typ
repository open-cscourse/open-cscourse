// 3.4.2 图3：电荷陷阱闪存单元阈值电压分布与页读块擦物理层级。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：阈值电压分布窗口 (0 .. 8.35)
  rect((0, 0), (8.35, 6.45), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((4.17, 6.05), anchor: "center", [闪存单元阈值电压 $V_"th"$ 分布])

  rect((0.30, 1.95), (8.05, 5.55), radius: 0.10, fill: white, stroke: 0.7pt + ink)

  // SLC 2 态
  content((0.92, 4.82), anchor: "center", tiny[SLC \ (2 态)])
  line((1.55, 4.50), (7.75, 4.50), stroke: 0.75pt + ink, mark: arrow(ink))
  box_node(draw, (1.85, 4.58), (4.05, 5.22), tiny[擦除态 1], bg: okcol.lighten(88%), c: okcol)
  line((4.65, 4.38), (4.65, 5.34), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  box_node(draw, (5.25, 4.58), (7.45, 5.22), tiny[编程态 0], bg: accent.lighten(90%), c: accent)

  // TLC 8 态
  content((0.92, 3.05), anchor: "center", tiny[TLC \ (8 态)])
  line((1.55, 2.55), (7.75, 2.55), stroke: 0.75pt + ink, mark: arrow(ink))
  let tlc_lbls = ("111", "110", "100", "000", "010", "011", "001", "101")
  for k in range(8) {
    let lx = 1.65 + k * 0.74
    box_node(draw, (lx, 2.63), (lx + 0.64, 3.50), tiny[#tlc_lbls.at(k)],
      bg: if k == 0 { okcol.lighten(88%) } else { accent.lighten(90%) },
      c: if k == 0 { okcol } else { accent }, r: 0.08)
  }
  content((4.65, 2.20), anchor: "center", tiny[阈值电压 $V_"th"$ 递增方向])

  box_node(draw, (0.30, 0.30), (8.05, 1.68),
    tiny[单单元存 3~4 位时电压裕度收窄 \ 步进编程变慢，擦写寿命由数万次降至千次],
    bg: white, c: accent)

  // 右栏：页读编程与整块擦除层级 (8.75 .. 17.20)
  rect((8.75, 0), (17.20, 6.45), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((12.97, 6.05), anchor: "center", [页读编程与整块擦除物理层级])

  rect((9.05, 1.95), (16.90, 5.55), radius: 0.12, fill: white, stroke: 0.85pt + bad)
  content((12.97, 5.20), anchor: "center", small(text(fill: bad)[闪存块 Block（128~512 页，整块原子擦除约 3 ms）]))

  let p_rows = (
    (4.12, "闪存页 Page 0 数据区 (4~16 KiB)", true),
    (3.18, "闪存页 Page 1 数据区 (4~16 KiB)", true),
    (2.24, "空白页 Page 2（全 1 待编程）", false),
  )
  for (py, txt, used) in p_rows {
    box_node(draw, (9.32, py), (14.65, py + 0.72),
      tiny[#txt],
      bg: if used { accent.lighten(90%) } else { okcol.lighten(90%) },
      c: if used { accent } else { okcol })
    box_node(draw, (14.80, py), (16.62, py + 0.72),
      tiny[带外 OOB], bg: grey)
  }

  box_node(draw, (9.05, 0.30), (16.90, 1.68),
    tiny[读（约 50 μs）与编程（约 500 μs）以页为最小粒度 \ 擦除回全 1 前禁止原地覆写，修改数据须异地写入新页],
    bg: bad.lighten(92%), c: bad)
})
