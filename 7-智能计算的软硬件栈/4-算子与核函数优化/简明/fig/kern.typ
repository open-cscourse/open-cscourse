// 7.4 算子与核函数优化简明版：片上几十千字节里的截留与流水（stage 0..6）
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
    // Roofline：平衡拐点 156 FLOP/Byte 把算子劈成左右两类
    line((0.5, 0.2), (10.8, 0.2), stroke: 1.1pt + ink, mark: m)
    line((0.5, 0.2), (0.5, 3.3), stroke: 1.1pt + ink, mark: m)
    content((10.9, 0.2), anchor: "west", text(size: 8pt)[算术强度（FLOP/B）])
    content((0.5, 3.55), text(size: 8pt)[吞吐])
    // 斜坡 + 平顶
    line((0.5, 0.35), (5.2, 2.7), stroke: 1.8pt + bad)
    line((5.2, 2.7), (10.2, 2.7), stroke: 1.8pt + accent)
    line((5.2, 0.2), (5.2, 2.7), stroke: (paint: ink.lighten(35%), thickness: 0.9pt, dash: "dashed"))
    content((5.2, -0.25), text(size: 7.8pt)[平衡点 156])

    circle((1.9, 1.05), radius: 0.11, fill: bad, stroke: none)
    content((2.1, 0.85), anchor: "west", text(size: 7.8pt, fill: bad)[逐元素、归一化、单样本解码\ 卡在带宽斜坡：靠合并访存与融合省往返])
    circle((7.6, 2.7), radius: 0.11, fill: accent, stroke: none)
    content((6.0, 2.1), anchor: "west", text(size: 7.8pt, fill: accent)[大矩阵乘与多通道卷积\ 靠片上分块复用爬上算力平顶])
  } else if stage == 1 {
    // 显存 -> 共享内存（省 B=128 倍片外读）-> 寄存器外积（再省 T=8 倍片上读）
    rect((0.0, 0.4), (2.7, 2.3), radius: 0.1, stroke: 1.1pt + ink, fill: luma(244))
    content((1.35, 1.6), text(size: 8.3pt)[片外高带宽显存])
    content((1.35, 1.0), text(size: 7.6pt)[$A, B$ 原矩阵])

    line((2.7, 1.35), (4.5, 1.35), stroke: 1.3pt + accent, mark: ma)
    content((3.6, 1.8), text(size: 7.6pt, fill: accent)[读量降 $B$ 倍])

    rect((4.5, 0.4), (7.8, 2.3), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(84%))
    content((6.15, 1.65), text(size: 8.3pt, fill: accent)[第一级：共享内存块])
    content((6.15, 1.0), text(size: 7.6pt)[$128 times 64$ 左右切片])

    line((7.8, 1.35), (9.6, 1.35), stroke: 1.3pt + accent, mark: ma)
    content((8.7, 1.8), text(size: 7.6pt, fill: accent)[读量再降 $T$ 倍])

    rect((9.6, 0.4), (13.0, 2.3), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(72%))
    content((11.3, 1.65), text(size: 8.3pt)[第二级：寄存器累加块])
    content((11.3, 1.0), text(size: 7.6pt)[每线程 $8 times 8$ 外积，不出片])
  } else if stage == 2 {
    // 上：乒乓双缓冲时间线（搬运与计算重叠）；下：按位异或交错打散 32 路存储体冲突
    content((-0.3, 2.3), anchor: "east", text(size: 8pt)[异步搬运])
    content((-0.3, 1.35), anchor: "east", text(size: 8pt)[矩阵计算])
    for i in range(4) {
      let x = i * 2.1
      let slot = calc.rem(i, 2)
      rect((x, 1.95), (x + 1.95, 2.6), radius: 0.06, stroke: 0.9pt + ink, fill: luma(242))
      content((x + 0.975, 2.27), text(size: 7.4pt)[搬块 #(i + 1) $->$ 槽 #slot])
      rect((x + 2.1, 1.0), (x + 4.05, 1.65), radius: 0.06, stroke: 1pt + accent, fill: accent.lighten(78%))
      content((x + 3.075, 1.32), text(size: 7.4pt)[算块 #(i + 1)（读槽 #slot）])
    }
    rect((0.0, -0.45), (10.45, 0.45), radius: 0.08, stroke: 1pt + accent, fill: accent.lighten(90%))
    content((5.22, 0.0), text(size: 7.9pt)[共享内存列号混入行号异或（$c' = c xor r$）：不花一字节填充即可消除 32 路存储体撞车])
  } else if stage == 3 {
    // FlashAttention：查询块常驻片上，键值块流过，用 e^(m - m') 在线修正累加器，2 GB 分数表零落地
    rect((0.0, 0.7), (2.5, 2.2), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(80%))
    content((1.25, 1.7), text(size: 8.2pt)[查询块 $Q_i$])
    content((1.25, 1.15), text(size: 7.5pt)[常驻片上])

    rect((3.4, 0.7), (6.3, 2.2), radius: 0.1, stroke: 1.1pt + ink, fill: luma(244))
    content((4.85, 1.7), text(size: 8.2pt)[键值块 $K_j, V_j$])
    content((4.85, 1.15), text(size: 7.5pt)[双缓冲流式扫过])
    line((2.5, 1.45), (3.4, 1.45), stroke: 1pt + ink, mark: m)
    line((6.3, 1.45), (7.3, 1.45), stroke: 1.2pt + accent, mark: ma)

    rect((7.3, 0.55), (12.8, 2.35), radius: 0.1, stroke: 1.3pt + accent, fill: accent.lighten(86%))
    content((10.05, 1.85), text(size: 8.3pt, fill: accent)[在线最大值重缩放累加器])
    content((10.05, 1.28), text(size: 7.7pt)[新块乘进前，旧分母与旧输出同乘 $e^(m - m')$])
    content((10.05, 0.8), text(size: 7.5pt, fill: bad)[单头 2 GB 中间分数表零字节落回显存])
  } else if stage == 4 {
    // 解码两处失衡修复：左 沿长键值缓存切分喂满百核；右 共享键值的 8 个查询头叠成矩阵块
    content((3.0, 2.65), text(size: 8.3pt)[沿长键值缓存切分：占满上百个核])
    for i in range(4) {
      let x = i * 1.52
      rect((x, 1.3), (x + 1.38, 2.15), radius: 0.07, stroke: 1pt + accent, fill: accent.lighten(82%))
      content((x + 0.69, 1.72), text(size: 7.5pt)[键值段 #(i + 1)])
      line((x + 0.69, 1.3), (3.0, 0.65), stroke: 0.9pt + accent, mark: ma)
    }
    rect((1.3, 0.0), (4.7, 0.65), radius: 0.07, stroke: 1.1pt + ink, fill: luma(244))
    content((3.0, 0.32), text(size: 7.6pt)[按指数重缩放公式归并])

    content((10.1, 2.65), text(size: 8.3pt, fill: accent)[头组打包：算术强度翻 8 倍])
    rect((7.4, 0.35), (9.6, 2.15), radius: 0.08, stroke: 1.2pt + accent, fill: accent.lighten(78%))
    content((8.5, 1.5), text(size: 7.9pt)[8 个查询头])
    content((8.5, 0.95), text(size: 7.4pt)[叠成 $8 times d$ 块])
    content((10.05, 1.25), text(size: 9pt)[$times$])
    rect((10.5, 0.35), (12.8, 2.15), radius: 0.08, stroke: 1.1pt + ink, fill: luma(244))
    content((11.65, 1.5), text(size: 7.9pt)[共用 1 份键值])
    content((11.65, 0.95), text(size: 7.4pt)[重启矩阵单元])
  } else if stage == 5 {
    // 无丢弃混合专家：散乱词元 -> 64 行块对齐前缀和重排 -> 单个常驻分组矩阵乘
    rect((0.0, 0.55), (3.1, 2.15), radius: 0.09, stroke: 1.1pt + bad, fill: bad.lighten(90%))
    content((1.55, 1.65), text(size: 8.1pt, fill: bad)[动态路由散乱词元])
    content((1.55, 1.05), text(size: 7.5pt)[各专家分到的行数悬殊])

    line((3.1, 1.35), (4.3, 1.35), stroke: 1.2pt + accent, mark: ma)
    rect((4.3, 0.55), (8.2, 2.15), radius: 0.09, stroke: 1.2pt + accent, fill: accent.lighten(84%))
    content((6.25, 1.65), text(size: 8.1pt, fill: accent)[块对齐前缀和重排])
    content((6.25, 1.05), text(size: 7.5pt)[按 64 行凑整块，只补极少尾块零])

    line((8.2, 1.35), (9.4, 1.35), stroke: 1.2pt + accent, mark: ma)
    rect((9.4, 0.55), (13.0, 2.15), radius: 0.09, stroke: 1.2pt + accent, fill: accent.lighten(72%))
    content((11.2, 1.65), text(size: 8.1pt)[单核持久化分组矩阵乘])
    content((11.2, 1.05), text(size: 7.5pt)[零词元丢弃，零主机同步])
  } else if stage == 6 {
    // 块级核函数语言与异构算子库的共同底线
    rect((0.0, 1.2), (6.0, 2.55), radius: 0.09, stroke: 1.2pt + accent, fill: accent.lighten(85%))
    content((3.0, 2.12), text(size: 8.3pt, fill: accent)[块级核函数语言（Triton / TileLang）])
    content((3.0, 1.58), text(size: 7.6pt)[程序员按二维张量块写，编译器排布向量、异或与屏障])

    rect((6.8, 1.2), (12.8, 2.55), radius: 0.09, stroke: 1.2pt + ink, fill: luma(244))
    content((9.8, 2.12), text(size: 8.3pt)[工业算子库与专用架构三级流水])
    content((9.8, 1.58), text(size: 7.6pt)[按形状分派微内核，或显式驱动搬入、计算、搬出队列])

    rect((1.2, -0.15), (11.6, 0.72), radius: 0.08, stroke: 1.1pt + accent, fill: accent.lighten(92%))
    content((6.4, 0.28), text(size: 8.1pt)[跨代芯片共同底线：不越过单核共享内存与寄存器红线，用片上复用配双缓冲藏住搬运])
  }
})
