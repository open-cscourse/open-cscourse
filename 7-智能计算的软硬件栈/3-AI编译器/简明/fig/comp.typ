// 7.3 AI编译器简明版：把计算图落到硅片上的三层漏斗（stage 0..6）
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)

#canvas(length: 0.8cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  let ma = (end: ">", fill: accent, scale: 0.7)
  let mb = (end: ">", fill: bad, scale: 0.7)

  if stage == 0 {
    // 左：乘法网 -> 核心原语漏斗；右：三层中间表示逐级下降
    for (i, n) in ([框架算子 A], [框架算子 B], [新组合算子]).enumerate() {
      let y = 2.6 - i * 1.1
      rect((0.0, y), (2.3, y + 0.75), radius: 0.08, stroke: 1pt + ink, fill: luma(244))
      content((1.15, y + 0.375), text(size: 7.8pt, n))
      line((2.3, y + 0.375), (3.4, 1.85), stroke: 0.9pt + accent, mark: ma)
    }
    rect((3.4, 1.35), (5.5, 2.35), radius: 0.1, stroke: 1.3pt + accent, fill: accent.lighten(84%))
    content((4.45, 1.85), text(size: 8.2pt, fill: accent)[几十个核心原语])

    let tiers = (
      (2.55, [第一层：图级中间表示], [跨算子融合、静态显存装箱]),
      (1.30, [第二层：循环程序级表示], [计算与调度分离、搜索分块]),
      (0.05, [第三层：硬件块与线程级], [匹配矩阵指令、异步预取流水]),
    )
    line((5.5, 1.85), (6.5, 2.95), stroke: 1.1pt + accent, mark: ma)
    for (idx, (y, t1, t2)) in tiers.enumerate() {
      rect((6.5, y), (12.8, y + 0.92), radius: 0.09, stroke: 1.1pt + accent,
        fill: accent.lighten(72% + idx * 8%))
      content((9.65, y + 0.62), text(size: 8.3pt, t1))
      content((9.65, y + 0.24), text(size: 7.6pt, t2))
      if idx < 2 {
        line((9.65, y), (9.65, y - 0.33), stroke: 1.1pt + accent, mark: ma)
      }
    }
    content((6.4, -0.65), text(size: 8.2pt)[把 $M times K times N$ 的手写核函数乘法网收成加法漏斗，再分三层把高维数学图落到二维矩阵硬件])
  } else if stage == 1 {
    // 具体长度守卫（每步重编译）vs 符号形状不等式守卫（编译一两次）
    rect((0.0, 1.65), (5.8, 2.85), radius: 0.1, stroke: 1.2pt + bad, fill: bad.lighten(90%))
    content((2.9, 2.45), text(size: 8.4pt, fill: bad)[写死具体长度：长度 $= 517$])
    content((2.9, 1.95), text(size: 7.8pt)[解码每步加一，长度变 $518, 519 dots$ 步步重编译])

    rect((6.8, 1.65), (12.8, 2.85), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(86%))
    content((9.8, 2.45), text(size: 8.4pt, fill: accent)[提升为符号形状：长度 $= s_0$])
    content((9.8, 1.95), text(size: 7.8pt)[剥离 $s_0 = 0, 1$ 广播特例，统一守卫 $s_0 >= 2$])

    line((9.8, 1.65), (8.2, 0.85), stroke: 1pt + ink, mark: m)
    line((9.8, 1.65), (11.3, 0.85), stroke: 1.2pt + accent, mark: ma)
    rect((6.6, 0.0), (9.5, 0.85), radius: 0.08, stroke: 1pt + ink, fill: luma(244))
    content((8.05, 0.42), text(size: 7.8pt)[$s_0 = 1$：零步长广播路])
    rect((9.8, 0.0), (12.8, 0.85), radius: 0.08, stroke: 1.2pt + accent, fill: accent.lighten(78%))
    content((11.3, 0.42), text(size: 7.8pt)[$s_0 >= 2$：一份通用编译核])
  } else if stage == 2 {
    // 左：尾声融合 320 MB -> 128 MB；右：跨外部核强行合并成环死锁
    content((3.1, 2.85), text(size: 8.5pt)[尾声融合省掉三次片外显存往返])
    rect((0.0, 1.55), (6.2, 2.45), radius: 0.08, stroke: 1.1pt + bad, fill: bad.lighten(90%))
    content((3.1, 2.0), text(size: 7.9pt, fill: bad)[四次独立核：矩阵乘 + 偏置 + 激活 + 残差 = 读写 320 MB])
    line((3.1, 1.55), (3.1, 1.05), stroke: 1.2pt + accent, mark: ma)
    rect((0.0, 0.15), (6.2, 1.05), radius: 0.08, stroke: 1.2pt + accent, fill: accent.lighten(84%))
    content((3.1, 0.6), text(size: 7.9pt, fill: accent)[片上累加器原地算完后三步：单核只读写 128 MB])

    content((9.9, 2.85), text(size: 8.5pt)[不能跨越外部核强行融合])
    rect((7.4, 1.75), (8.9, 2.45), radius: 0.08, stroke: 1pt + accent, fill: accent.lighten(84%))
    content((8.15, 2.1), text(size: 7.8pt)[激活 A])
    rect((9.4, 0.85), (11.1, 1.55), radius: 0.08, stroke: 1.1pt + ink, fill: luma(242))
    content((10.25, 1.2), text(size: 7.8pt)[外部卷积])
    rect((11.4, 1.75), (12.8, 2.45), radius: 0.08, stroke: 1pt + accent, fill: accent.lighten(84%))
    content((12.1, 2.1), text(size: 7.8pt)[加法 B])
    line((8.9, 2.1), (11.4, 2.1), stroke: 0.9pt + ink, mark: m)
    line((8.5, 1.75), (9.4, 1.2), stroke: 1.1pt + bad, mark: mb)
    line((11.1, 1.2), (11.8, 1.75), stroke: 1.1pt + bad, mark: mb)
    rect((7.25, 1.62), (12.95, 2.58), radius: 0.1, stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"))
    content((10.1, 0.3), text(size: 7.8pt, fill: bad)[合入同一核会与外部卷积互相等待成环])
  } else if stage == 3 {
    // 静态显存装箱：6 个临时张量独立分配 64 MB vs 按存活区间与体积降序装箱 36 MB
    content((2.2, 3.1), text(size: 8.4pt)[各自独占：峰值 64 MB])
    rect((0.2, 0.0), (4.2, 2.7), stroke: 1.1pt + bad, fill: bad.lighten(92%))
    for k in range(5) {
      line((0.2, 0.54 * (k + 1)), (4.2, 0.54 * (k + 1)), stroke: 0.6pt + bad.lighten(40%))
    }
    content((2.2, 1.35), text(size: 8pt, fill: bad)[早死的张量也不让座])

    content((9.2, 3.1), text(size: 8.4pt, fill: accent)[按存活时间段共用连续工作区：峰值 36 MB])
    // 横轴：执行步 0..5，纵轴：0..36 MB（高度 1.8）
    rect((5.8, 0.0), (12.6, 1.8), stroke: 1.1pt + ink, fill: white)
    // T3 (16 MB, 步 2..4) 贴底
    rect((8.0, 0.0), (11.2, 0.8), stroke: 1pt + accent, fill: accent.lighten(65%))
    content((9.6, 0.4), text(size: 7.5pt)[T3 (16 MB)])
    // T1 (12 MB, 步 0..2) 与 T5 (8 MB, 步 4..5) 共用底部两侧
    rect((5.8, 0.0), (8.0, 0.6), stroke: 0.9pt + accent, fill: accent.lighten(82%))
    content((6.9, 0.3), text(size: 7.3pt)[T1])
    rect((11.2, 0.0), (12.6, 0.45), stroke: 0.9pt + accent, fill: accent.lighten(82%))
    content((11.9, 0.22), text(size: 7.3pt)[T5])
    // T2 (12 MB, 步 1..3) 与 T4 (8 MB, 步 3..5) 叠在中间层
    rect((6.9, 0.8), (9.8, 1.4), stroke: 0.9pt + accent, fill: accent.lighten(78%))
    content((8.35, 1.1), text(size: 7.3pt)[T2 (12 MB)])
    rect((9.8, 0.8), (12.2, 1.25), stroke: 0.9pt + accent, fill: accent.lighten(86%))
    content((11.0, 1.02), text(size: 7.3pt)[T4])
    // T0 残差支路 (8 MB, 步 0..4) 在顶层
    rect((5.8, 1.4), (11.2, 1.8), stroke: 0.9pt + ink, fill: luma(236))
    content((8.5, 1.6), text(size: 7.3pt)[长寿残差 T0 (8 MB)])
    content((9.2, -0.55), text(size: 8pt)[编译期已知谁哪一步诞生、哪一步用完，大块先贴底排座即可压到并发存活下界])
  } else if stage == 4 {
    // 同一 512 阶矩阵乘在 64 KB 片上存储硬上限下的三组循环分块对比
    let bars = (
      (0.4, [瘦小分块 $4 times 4 times 4$], [片上仅占 64 B], [片外重读 128 MB，慢], 0.35, bad),
      (4.8, [均衡分块 $128 times 128 times 64$], [片上占 32 KB $lt.eq$ 64 KB], [片外只读 4 MB，快几十倍], 2.15, accent),
      (9.2, [越界分块 $256 times 256 times 128$], [需要 128 KB $>$ 64 KB], [装不进片上存储，直接淘汰], 0.25, bad),
    )
    for (x, t1, t2, t3, h, col) in bars {
      rect((x, 0.9), (x + 3.8, 0.9 + h), radius: 0.08, stroke: 1.2pt + col, fill: col.lighten(82%))
      content((x + 1.9, 0.55), text(size: 8.1pt, fill: col, t1))
      content((x + 1.9, 0.1), text(size: 7.6pt, t2))
      content((x + 1.9, -0.35), text(size: 7.6pt, fill: col, t3))
    }
    line((0.0, 0.9), (13.4, 0.9), stroke: 1pt + ink)
    content((6.7, 3.55), text(size: 8.4pt)[同一行矩阵乘公式，计算与调度分离后只改分块大小，有效吞吐相差几十倍])
  } else if stage == 5 {
    // 左：最内层 16x16x16 循环子树张量化为一条矩阵指令；右：预取深度与 255 寄存器溢出红线
    rect((0.0, 0.5), (2.7, 2.3), radius: 0.08, stroke: 1pt + ink, fill: luma(244))
    content((1.35, 1.65), text(size: 8pt)[最内层三重循环])
    content((1.35, 1.05), text(size: 7.5pt)[$16 times 16 times 16$ 标量乘加])
    line((2.7, 1.4), (3.8, 1.4), stroke: 1.3pt + accent, mark: ma)
    content((3.25, 1.8), text(size: 7.4pt, fill: accent)[张量化])
    rect((3.8, 0.5), (6.6, 2.3), radius: 0.08, stroke: 1.2pt + accent, fill: accent.lighten(84%))
    content((5.2, 1.65), text(size: 8.1pt, fill: accent)[单条矩阵硬件指令])
    content((5.2, 1.05), text(size: 7.5pt)[配 128 位对齐异步搬运])

    rect((7.5, 0.5), (13.0, 2.3), radius: 0.08, stroke: 1.1pt + ink, fill: luma(247))
    content((10.25, 1.92), text(size: 8.1pt)[多级预取受单线程寄存器硬上限约束])
    rect((7.8, 1.1), (10.3, 1.5), stroke: 0.9pt + accent, fill: accent.lighten(75%))
    content((9.05, 1.3), text(size: 7.3pt)[适度预取：掩盖访存延迟])
    rect((10.5, 1.1), (12.7, 1.5), stroke: 0.9pt + bad, fill: bad.lighten(85%))
    content((11.6, 1.3), text(size: 7.3pt, fill: bad)[$> 255$：溢出回片外])
    content((10.25, 0.75), text(size: 7.4pt)[寄存器占太多还会压低同核驻留线程束数目])
  } else if stage == 6 {
    // 厂商算子库 vs 全融合生成的反转点 + 编译器与专用手写核函数的分工边界
    rect((0.0, 1.45), (6.1, 2.65), radius: 0.09, stroke: 1.2pt + ink, fill: luma(244))
    content((3.05, 2.25), text(size: 8.3pt)[大收缩维（算力占大头）])
    content((3.05, 1.75), text(size: 7.7pt)[调厂商精调矩阵库 + 独立尾声核更快])

    rect((6.7, 1.45), (12.8, 2.65), radius: 0.09, stroke: 1.2pt + accent, fill: accent.lighten(84%))
    content((9.75, 2.25), text(size: 8.3pt, fill: accent)[窄收缩维（显存往返占大头）])
    content((9.75, 1.75), text(size: 7.7pt)[编译器生成全融合核省掉一次读写反超])

    rect((0.0, -0.15), (6.1, 0.95), radius: 0.09, stroke: 1.1pt + accent, fill: accent.lighten(88%))
    content((3.05, 0.6), text(size: 8.1pt, fill: accent)[通用编译器包揽：规整访存受限算子链])
    content((3.05, 0.12), text(size: 7.5pt)[门控激活、位置编码、层归一化与显存装箱])

    rect((6.7, -0.15), (12.8, 0.95), radius: 0.09, stroke: 1.1pt + bad, fill: bad.lighten(90%))
    content((9.75, 0.6), text(size: 8.1pt, fill: bad)[交回专用核函数：打破静态循环假设])
    content((9.75, 0.12), text(size: 7.5pt)[在线重缩放注意力、运行时页表寻址、动态专家路由])
  }
})
