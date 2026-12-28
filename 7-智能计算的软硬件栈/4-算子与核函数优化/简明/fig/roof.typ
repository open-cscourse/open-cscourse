// stage 0 算术强度分水岭（312 TFLOP/s 配 2.0 TB/s，平衡拐点 156 FLOP/Byte）与两类算子出路
// stage 1 片上 32 路存储体异或交错排布（左）与卷积向分块矩阵乘的两种化归（右）
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))

#if stage == 0 {
  canvas(length: 0.97cm, {
    import draw: *
    // 左侧对数坐标 Roofline（x 从 0.9 到 8.4，y 从 0.7 到 4.7）
    // 横轴 log2(I) 从 -3 (1/8) 到 9.5 (约 724) -> X(lg) = 1.0 + (lg + 3) * 0.58
    // 纵轴 log2(P) 从 -1 (0.5) 到 9 (512 TFLOP/s) -> Y(lg) = 0.8 + (lg + 1) * 0.38
    let X(i) = 1.0 + (calc.log(i, base: 2) + 3.0) * 0.58
    let Y(p) = 0.8 + (calc.log(p, base: 2) + 1.0) * 0.38
    let pt(i, p) = (X(i), Y(p))
    let peak = 312.0
    let bw = 2.0 // TB/s => I (FLOP/B) * 2.0 = TFLOP/s
    let ridge = 156.0

    // 背景分区着色
    rect((X(0.125), Y(0.5)), (X(ridge), Y(480)), fill: warn.lighten(95%), stroke: none)
    rect((X(ridge), Y(0.5)), (X(680), Y(480)), fill: accent.lighten(94%), stroke: none)

    // 坐标轴
    line(pt(0.125, 0.5), pt(720, 0.5), stroke: 0.85pt + ink, mark: arrow(ink))
    line(pt(0.125, 0.5), pt(0.125, 520), stroke: 0.85pt + ink, mark: arrow(ink))

    for (i, lab) in ((0.25, [0.25]), (1, [1]), (4, [4]), (16, [16]), (64, [64]), (156, [156]), (512, [512])) {
      line((X(i), Y(0.5)), (X(i), Y(0.5) - 0.1), stroke: 0.65pt + ink)
      let col = if i == 156 { warn } else { ink }
      content((X(i), Y(0.5) - 0.25), text(size: 5.8pt, fill: col, weight: if i == 156 { "bold" } else { "regular" }, lab))
    }
    for (p, lab) in ((1, [1]), (8, [8]), (64, [64]), (312, [312])) {
      line((X(0.125), Y(p)), (X(0.125) - 0.1, Y(p)), stroke: 0.65pt + ink)
      content((X(0.125) - 0.16, Y(p)), anchor: "east", text(size: 5.8pt, lab))
    }
    content((X(14), 0.14), text(size: 6.2pt)[算术强度 $I$（FLOP/Byte，对数刻度）])
    content((0.12, Y(28)), angle: 90deg, text(size: 6.2pt)[实测吞吐（TFLOP/s）])

    // 拐点虚线与屋顶线
    line(pt(ridge, 0.5), pt(ridge, peak), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
    line(pt(0.25, 0.5), pt(ridge, peak), pt(680, peak), stroke: 1.7pt + accent)
    content((X(4.5), Y(16)), angle: 26deg, text(size: 6.0pt, fill: accent, weight: "bold")[带宽斜坡 $I times 2.0$ TB/s])
    content((X(340), Y(peak) + 0.24), text(size: 6.0pt, fill: accent, weight: "bold")[算力平顶 312 TFLOP/s])

    // 落点与演进箭头
    // 1. 激活 / RMSNorm / Softmax (I ≈ 0.5)
    circle(pt(0.5, 1.0), radius: 0.09, fill: warn, stroke: none)
    content((X(0.5) + 0.12, Y(1.0) - 0.22), anchor: "north-west",
      tiny[#text(fill: warn)[激活、归一化、朴素矩阵乘（$I approx 0.5$）]])
    // 融合右移箭头
    line(pt(0.5, 1.0), pt(2.5, 5.0), stroke: 1.0pt + warn, mark: arrow(warn))
    content((X(1.3) - 0.1, Y(3.3) + 0.22), anchor: "south", tiny[#text(fill: warn)[片上融合减往返]])

    // 2. 分块大跃迁 (0.5 -> 220)
    circle(pt(240, peak), radius: 0.1, fill: accent, stroke: none)
    bezier((X(1.0), Y(1.6)), (X(230), Y(peak) - 0.18), (X(36), Y(4.0)),
      stroke: 1.15pt + accent, mark: arrow(accent))
    content((X(22), Y(3.2)), anchor: "north",
      tiny[#text(fill: accent, weight: "bold")[片上双层分块将复用推高 $B$ 倍越过 156]])

    // 右侧两类算子决策卡片（x 从 8.85 到 13.55）
    unit(draw, (8.85, 2.85), (13.55, 4.72),
      align(center)[
        #text(size: 6.6pt, weight: "bold", fill: warn)[访存受限区（拐点左侧，$I < 156$）]\
        #v(2pt)
        #tiny[激活、RMSNorm、Softmax、解码矩阵向量乘]\
        #tiny[算术单元九成以上周期闲置等待片外总线]\
        #tiny[方向一是 128 位合并向量化用满 2.0 TB/s]\
        #tiny[方向二是跨算子片上融合省去中间显存往返]
      ], bad: true)

    unit(draw, (8.85, 0.72), (13.55, 2.58),
      align(center)[
        #text(size: 6.6pt, weight: "bold", fill: accent)[计算密集区（拐点右侧，$I >= 156$）]\
        #v(2pt)
        #tiny[大尺寸矩阵乘、多通道卷积、长序列预填充]\
        #tiny[每读 1 个 2 字节半精度数须算满 312 FLOP]\
        #tiny[方向一是共享内存加寄存器分块留住片上复用]\
        #tiny[方向二是异或无冲突排布配双缓冲隐藏搬运]
      ], new: true)
  })
} else {
  canvas(length: 0.97cm, {
    import draw: *
    // 左半栏 片上共享内存 32 路存储体冲突与异或 Swizzle（0.0 到 6.45）
    rect((0.0, 0.2), (6.45, 4.85), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(96%))
    content((3.22, 4.58), text(size: 6.6pt, weight: "bold", fill: accent)[片上共享内存 32 路存储体（每体宽 4 字节）])

    // 未交错示意（4x4 缩影）
    content((1.62, 4.12), tiny[#text(fill: warn, weight: "bold")[直接按行存放（同列落入同一体）]])
    let cw = 0.62
    let ch = 0.42
    for r in range(4) {
      for c in range(4) {
        let x = 0.35 + c * cw
        let y = 3.45 - r * ch
        let hit = c == 0
        rect((x, y), (x + cw - 0.04, y + ch - 0.04), radius: 0.05,
          fill: if hit { warn.lighten(82%) } else { white },
          stroke: 0.65pt + if hit { warn } else { ink.lighten(40%) })
        content((x + cw / 2 - 0.02, y + ch / 2 - 0.02),
          tiny[#text(fill: if hit { warn } else { ink })[B#c]])
      }
    }
    content((1.62, 1.88), tiny[#text(fill: warn)[同列落入 B0 串行访问]])

    // 异或 Swizzle 示意
    content((4.82, 4.12), tiny[#text(fill: accent, weight: "bold")[异或交错 $c' = c xor r$（零填充）]])
    let xors = ((0, 1, 2, 3), (1, 0, 3, 2), (2, 3, 0, 1), (3, 2, 1, 0))
    for r in range(4) {
      for c in range(4) {
        let b = xors.at(r).at(c)
        let x = 3.55 + c * cw
        let y = 3.45 - r * ch
        let hit = c == 0
        rect((x, y), (x + cw - 0.04, y + ch - 0.04), radius: 0.05,
          fill: if hit { accent.lighten(80%) } else { white },
          stroke: 0.65pt + if hit { accent } else { ink.lighten(40%) })
        content((x + cw / 2 - 0.02, y + ch / 2 - 0.02),
          tiny[#text(fill: if hit { accent } else { ink }, weight: if hit { "bold" } else { "regular" })[B#b]])
      }
    }
    content((4.82, 1.88), tiny[#text(fill: accent)[分落 B0 至 B3 单拍并出]])

    unit(draw, (0.3, 0.45), (6.15, 1.48),
      align(center)[
        #small[行号按位异或混入列存储体编号]\
        #tiny[无需额外填充字节，严格保持 16 字节向量对齐与单拍满带宽]
      ], bg: white, new: true)

    // 右半栏 卷积向分块矩阵乘引擎的两种化归（6.85 到 13.55）
    rect((6.85, 0.2), (13.55, 4.85), radius: 0.12, stroke: 0.9pt + ink, fill: luma(248))
    content((10.2, 4.58), text(size: 6.6pt, weight: "bold", fill: ink)[二维卷积向同一套分块矩阵乘引擎化归])

    unit(draw, (7.1, 2.75), (9.05, 4.15),
      align(center)[#small[多通道卷积]\ #tiny[$3 times 3$ 滑窗]\ #tiny[七重循环寻址散]])

    unit(draw, (9.55, 3.52), (13.32, 4.34),
      align(center)[#small[#text(fill: accent, weight: "bold")[隐式 Im2Col 分块矩阵乘]]\ #tiny[搬入片上即时算偏移，免 9 倍膨胀]],
      new: true, bg: white)

    unit(draw, (9.55, 2.42), (13.32, 3.32),
      align(center)[#small[#text(fill: accent, weight: "bold")[二维 Winograd $F(2 times 2, 3 times 3)$]]\ #tiny[加减变换转 16 路矩阵乘，乘法剩 4/9]],
      new: true, bg: white)

    line((9.05, 3.72), (9.55, 3.92), stroke: 0.85pt + accent, mark: arrow(accent))
    line((9.05, 3.18), (9.55, 2.92), stroke: 0.85pt + accent, mark: arrow(accent))

    unit(draw, (7.1, 0.45), (13.32, 2.05),
      align(center)[
        #small[两种化归最终都收敛回张量核心分块矩阵乘]\
        #tiny[显式展开将特征图放大 9 倍，隐式展开零额外显存]\
        #tiny[Winograd 加速 2.25 倍，分块过大易放大半精度误差]
      ], bg: white)
  })
}
