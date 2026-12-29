// 9.2.3 图 2 碎片化高通量测序读长误差权衡与二级生物信息学流水线耗时剖析。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧面板 碎片测序与两代技术权衡 (0 .. 6.80)
  rect((0, 0.10), (6.80, 7.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.40, 7.12), anchor: "center", [*高通量碎片测序与两代读长误差权衡*])

  unit(draw, (0.25, 5.62), (6.55, 6.76),
    align(center)[#small[*人类单倍体参考序列（约 $3.2 times 10^9$ bp，2 比特约 800 MB）*]\
      #tiny[`左翼唯一区` | #text(fill: warn)[*长重复元件区（数千 bp）*] | `右翼唯一区`]],
    bg: white, c: ink, w: 0.8pt)

  unit(draw, (0.25, 3.04), (6.55, 5.34),
    align(center)[#small(text(fill: accent)[*二代短读长测序（如 Illumina 边合成边测序）*])\ #v(2pt)
      #tiny[读长固定 `100-300 bp`，单碱基错误率约 `0.1%`（替换为主）\
        单次运行产出数十亿读段，`30x` 覆盖吞吐极高且成本低\
        #text(fill: warn)[读长短于长重复区，落入重复区内部时无法唯一消歧]]],
    new: true, w: 0.85pt)

  unit(draw, (0.25, 0.34), (6.55, 2.76),
    align(center)[#small(text(fill: purple)[*三代单分子长读长测序（纳米孔与 PacBio HiFi）*])\ #v(2pt)
      #tiny[读长跨度 `10 kbp-1 Mbp`，整条跨越长重复区与结构变异\
        纳米孔测单链过孔皮安级电流，HiFi 环形多轮测序取一致\
        #text(fill: warn)[原始单次过孔错误率曾达 `5%-15%` 且富含插入缺失]]],
    bg: purple.lighten(93%), c: purple, w: 0.85pt)

  // 右侧面板 标准二级分析软件流水线与耗时剖析 (7.10 .. 14.00)
  rect((7.10, 0.10), (14.00, 7.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.55, 7.12), anchor: "center", [*标准二级分析流水线与计算访存瓶颈*])

  unit(draw, (7.35, 5.76), (13.75, 6.76),
    align(center)[#small[*1. 测序仪原始物理信号*]\ #tiny[光学荧光图像序列或纳米孔皮安级电流采样流]],
    bg: white, c: ink)

  line((10.55, 5.76), (10.55, 5.34), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (7.35, 3.96), (13.75, 5.32),
    align(center)[#small(text(fill: warn)[*2. 碱基识别 Basecalling（深度神经网络解码）*])\
      #tiny[输出 `FASTQ` 文本（`30x` 约 `100-200 GB`），含质量分 $Q = -10 log_10 P_"err"$]],
    bg: warn.lighten(92%), c: warn, w: 0.9pt)

  line((10.55, 3.96), (10.55, 3.54), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (7.35, 2.18), (13.75, 3.52),
    align(center)[#small(text(fill: warn)[*3. 读段映射 Read Mapping（近似匹配与排序）*])\
      #tiny[输出比对文件 `SAM / BAM / CRAM`，占据计算与访存带宽主体]],
    bg: warn.lighten(92%), c: warn, w: 0.9pt)

  line((10.55, 2.18), (10.55, 1.76), stroke: 0.85pt + safe, mark: arrow(safe))

  unit(draw, (7.35, 0.34), (13.75, 1.74),
    align(center)[#small(text(fill: safe)[*4. 变异检测 Variant Calling（重组装与似然判别）*])\
      #tiny[输出差异表 `VCF`（SNV 与 Indel）；*步骤 2 与 3 合计占总耗时 65%-80%*]],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)
})
