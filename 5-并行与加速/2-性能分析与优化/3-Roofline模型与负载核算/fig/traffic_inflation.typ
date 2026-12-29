#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let draw_cacheline(x0, y0, used_slots, col, title) = {
    content((x0, y0 + 0.86), anchor: "west", tiny(title))
    for i in range(8) {
      let active = i < used_slots
      let fc = if active { col.lighten(78%) } else { grey }
      let sc = if active { col } else { grey.darken(25%) }
      rect((x0 + i * 0.34, y0), (x0 + (i + 1) * 0.34, y0 + 0.56), fill: fc, stroke: 0.6pt + sc)
    }
  }

  // Row 1
  let y1 = 5.45
  rect((0.0, y1 - 0.42), (10.75, y1 + 1.42), radius: 0.12, fill: okcol.lighten(95%), stroke: 0.7pt + okcol)
  draw_cacheline(0.30, y1, 8, okcol, [冷读 $A$ 行（64 B 全用）])
  draw_cacheline(3.75, y1, 8, okcol, [冷读 $B$ 行（64 B 全用）])
  draw_cacheline(7.20, y1, 8, accent, [流式直写 $C$ 行（64 B）])
  box_card(draw, (11.15, y1 - 0.42), (16.75, y1 + 1.42),
    [#text(fill: okcol)[理想流式合并访问] \ #v(3pt)
     #tiny[单元素均摊 $Q_"min" = 24$ B \ 算术强度 $I = 1 \/ 24$ FLOP/B]],
    bg: okcol.lighten(92%), c: okcol, w: 0.85pt)

  // Row 2
  let y2 = 2.95
  rect((0.0, y2 - 0.42), (10.75, y2 + 1.42), radius: 0.12, fill: gold.lighten(95%), stroke: 0.7pt + gold)
  draw_cacheline(0.25, y2, 8, okcol, [读 $A, B$ 两行（128 B）])
  draw_cacheline(3.75, y2, 8, gold, [写分配回读旧 $C$ 行])
  draw_cacheline(7.20, y2, 8, gold, [淘汰刷回脏 $C$ 行])
  box_card(draw, (11.15, y2 - 0.42), (16.75, y2 + 1.42),
    [#text(fill: gold)[写分配双倍写流量] \ #v(3pt)
     #tiny[写缺失先回读目标行，$Q = 32$ B \ 算术强度降至 $1 \/ 32$ FLOP/B]],
    bg: gold.lighten(92%), c: gold, w: 0.85pt)

  // Row 3
  let y3 = 0.45
  rect((0.0, y3 - 0.42), (10.75, y3 + 1.42), radius: 0.12, fill: bad.lighten(95%), stroke: 0.7pt + bad)
  draw_cacheline(0.25, y3, 1, bad, [跨步读 $A$（仅用 8 B）])
  draw_cacheline(3.75, y3, 1, bad, [跨步读 $B$（仅用 8 B）])
  draw_cacheline(7.20, y3, 1, bad, [跨步写 $C$（浪费 56 B）])
  box_card(draw, (11.15, y3 - 0.42), (16.75, y3 + 1.42),
    [#text(fill: bad)[跨步非对齐流量膨胀] \ #v(3pt)
     #tiny[每 64 B 缓存行仅消费 8 B \ 总线流量膨胀 $8$ 倍，强度剧降]],
    bg: bad.lighten(92%), c: bad, w: 0.85pt)
})
