// 高通量测序两代技术路线：短读长与长读长的读长-误码权衡与重复区消歧
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 5.4), (17.6, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.22), anchor: "center", [参考基因组长重复区与两代读长覆盖视野])

  boxnode(draw, (0.5, 5.75), (4.4, 6.75), small[唯一左翼], bg: blue_bg, c: blue)
  boxnode(draw, (4.5, 5.75), (13.1, 6.75), small(text(fill: orange)[长重复区（如 6 kbp LINE-1 多拷贝）]), bg: orange_bg, c: orange)
  boxnode(draw, (13.2, 5.75), (17.1, 6.75), small[唯一右翼], bg: blue_bg, c: blue)

  rect((0, 2.75), (17.6, 5.05), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((2.6, 4.68), anchor: "center", small(text(fill: blue)[二代短读长（Illumina SBS）]))

  boxnode(draw, (0.5, 3.05), (5.0, 4.25),
    tiny[光学荧光合成测序\ 100–300 bp，误码 0.1%],
    bg: white, c: blue)

  boxnode(draw, (6.0, 3.55), (8.6, 4.25), tiny(text(fill: redc)[150 bp 读段]), bg: red_bg, c: redc)
  boxnode(draw, (9.2, 3.55), (11.8, 4.25), tiny(text(fill: redc)[150 bp 读段]), bg: red_bg, c: redc)
  content((8.9, 3.12), anchor: "center", tiny(text(fill: redc)[落入重复区内部，无法唯一消歧]))

  boxnode(draw, (12.4, 3.05), (17.1, 4.25),
    tiny(text(fill: blue)[高通量、极低成本\ 重复区与大变异盲区]),
    bg: blue_bg, c: blue)

  rect((0, 0.0), (17.6, 2.4), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((3.1, 2.04), anchor: "center", small(text(fill: green)[三代长读长（ONT / HiFi）]))

  boxnode(draw, (0.5, 0.3), (5.0, 1.55),
    tiny[纳米孔电流或绕环测序\ 读长 10 kbp–1 Mbp],
    bg: white, c: green)

  boxnode(draw, (5.2, 0.85), (12.2, 1.55),
    tiny(text(fill: green)[20 kbp 长读段锚定两侧翼区并跨越重复]),
    bg: green_bg, c: green)
  content((8.7, 0.42), anchor: "center", tiny(text(fill: slate)[ONT 需深度网络解码，富含插入缺失]))

  boxnode(draw, (12.4, 0.3), (17.1, 1.55),
    tiny(text(fill: green)[跨越重复与结构变异\ 插入缺失与比对算力]),
    bg: green_bg, c: green)
})
