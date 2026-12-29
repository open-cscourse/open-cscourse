#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (8.6, 7.6), radius: 0.16, fill: grey.lighten(40%), stroke: 0.85pt + ink.lighten(35%))
  content((4.3, 7.05), anchor: "center", text(fill: ink)[六种循环轴序的最内层步长])

  box_node(draw, (0.35, 5.05), (8.25, 6.45),
    small[#text(fill: bad)[内积组 i-j-k / j-i-k（内层 k）] \
      #tiny[`A` 步长 1，`B[k][j]` 跨行步长 $N$]],
    bg: bad.lighten(93%), c: bad)

  box_node(draw, (0.35, 3.30), (8.25, 4.70),
    small[#text(fill: gold)[列流组 j-k-i / k-j-i（内层 i）] \
      #tiny[`A[i][k]` 与 `C[i][j]` 均跨行步长 $N$]],
    bg: gold.lighten(93%), c: gold)

  box_node(draw, (0.35, 1.55), (8.25, 2.95),
    small[#text(fill: okcol)[行流组 i-k-j / k-i-j（内层 j）] \
      #tiny[`A` 驻寄存器，`B` 与 `C` 均步长 1]],
    bg: okcol.lighten(93%), c: okcol)

  content((4.3, 0.78), anchor: "center", tiny[有效带宽服从 $B_"eff" = B_"peak" \/ min(k, 8)$])

  rect((9.0, 0), (17.6, 7.6), radius: 0.16, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((13.3, 7.05), anchor: "center", text(fill: accent)[64 B 缓存行（8 个 FP64）利用率])

  rect((9.35, 3.95), (17.25, 6.45), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((13.3, 6.02), anchor: "center", small(text(fill: bad)[步长 $N$：仅用 8 B（12.5%）]))
  for idx in range(8) {
    let fc = if idx == 1 { bad.lighten(55%) } else { grey }
    rect((9.9 + idx * 0.85, 4.92), (9.9 + (idx + 1) * 0.85, 5.56), fill: fc, stroke: 0.6pt + ink)
  }
  content((13.3, 4.40), anchor: "center", tiny[每搬 64 B 算 2 FLOP，$I = 1 \/ 32$ FLOP/B])

  rect((9.35, 0.55), (17.25, 3.45), radius: 0.14, fill: white, stroke: 0.8pt + okcol)
  content((13.3, 3.00), anchor: "center", small(text(fill: okcol)[步长 1：满载 64 B（100%）]))
  for idx in range(8) {
    rect((9.9 + idx * 0.85, 1.88), (9.9 + (idx + 1) * 0.85, 2.52),
      fill: okcol.lighten(58%), stroke: 0.6pt + ink)
  }
  content((13.3, 1.15), anchor: "center",
    tiny[8 元素全命中并激活预取，$I = 1 \/ 4$ FLOP/B])
})
