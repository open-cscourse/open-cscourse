// 二级基因组分析端到端流水线与数据搬运、算力瓶颈分布（30x 人类全基因组）
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.8), anchor: "center", [30x 人类全基因组二级分析流水线与性能瓶颈])

  boxnode(draw, (0.4, 4.1), (3.9, 6.1),
    small[原始信号\ 荧光图像 /\ 皮安电流\ POD5],
    bg: white, c: slate)
  line((3.9, 5.1), (4.6, 5.1), stroke: 0.9pt + slate, mark: arrow(slate))

  boxnode(draw, (4.6, 4.1), (8.6, 6.1),
    small(text(fill: orange)[1. 碱基识别\ 深度网络解码\ FASTQ\ 约 240 GB]),
    bg: orange_bg, c: orange)
  line((8.6, 5.1), (9.3, 5.1), stroke: 0.9pt + orange, mark: arrow(orange))

  boxnode(draw, (9.3, 4.1), (13.3, 6.1),
    small(text(fill: redc)[2. 读段映射\ 6.4 亿条对齐\ SAM / BAM\ 排序去重]),
    bg: red_bg, c: redc)
  line((13.3, 5.1), (14.0, 5.1), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (14.0, 4.1), (17.2, 6.1),
    small(text(fill: green)[3. 变异检测\ 堆叠推断\ VCF 差异表\ 约数百 MB]),
    bg: green_bg, c: green)

  content((8.8, 3.5), anchor: "center", tiny(text(fill: slate)[端到端耗时与主存带宽占比]))
  rect((0.5, 2.35), (5.8, 3.15), radius: 0.08, fill: orange_bg, stroke: 0.8pt + orange)
  content((3.15, 2.75), anchor: "center", tiny(text(fill: orange)[碱基识别（GPU 算力）]))

  rect((5.85, 2.35), (13.6, 3.15), radius: 0.08, fill: red_bg, stroke: 0.8pt + redc)
  content((9.725, 2.75), anchor: "center", tiny(text(fill: redc)[读段映射与排序（两步合占 65%–80%）]))

  rect((13.65, 2.35), (17.1, 3.15), radius: 0.08, fill: green_bg, stroke: 0.8pt + green)
  content((15.375, 2.75), anchor: "center", tiny(text(fill: green)[变异检测 20%–35%]))

  boxnode(draw, (0.5, 0.35), (8.4, 1.8),
    tiny(text(fill: blue)[参考 3.2 Gbp（2 bit 仅 800 MB）\ 30x FASTQ 达 240 GB（膨胀 300 倍）]),
    bg: blue_bg, c: blue)

  boxnode(draw, (8.9, 0.35), (17.1, 1.8),
    tiny(text(fill: redc)[瓶颈：随机索引访存与假候选搬运\ 首要加速靶点：碱基识别与读段映射]),
    bg: white, c: redc)
})
