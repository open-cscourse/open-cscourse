// 贯穿全节的核心物理模型，片上存储截留重复读写配双缓冲隐藏片外搬运。
// stage 0 共享内存加寄存器两级二维外积分块，将片外复用推高 B 倍、片上读带宽再降 T 倍
// stage 1 乒乓双缓冲与满空异步屏障，把片外搬运完全藏进张量核心计算时间里
// stage 2 在线最大值重缩放（FlashAttention），让 N=32768 时单头 2 GiB 中间分数矩阵零字节出片
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))

#if stage == 0 {
  canvas(length: 0.97cm, {
    import draw: *
    // 1. 片外高带宽显存 HBM
    unit(draw, (0.0, 0.85), (2.75, 4.55),
      align(center)[
        #text(size: 6.8pt, weight: "bold")[片外显存 HBM]\
        #tiny[带宽 2.0 TB/s]\
        #v(4pt)
        #small[左矩阵 $A$（$M times K$）]\
        #small[右矩阵 $B$（$K times N$）]\
        #v(4pt)
        #tiny[朴素内积强度仅 0.5]\
        #tiny[不及拐点三百分之一]
      ])

    // 2. 片上共享内存 / 便笺
    rect((3.75, 0.85), (7.65, 4.55), radius: 0.12, stroke: 1.0pt + accent, fill: accent.lighten(95%))
    content((5.7, 4.28), text(size: 6.6pt, weight: "bold", fill: accent)[片上共享内存（164 至 228 KiB）])
    unit(draw, (3.95, 2.85), (7.45, 3.88),
      align(center)[#small[$A$ 块 $B times B_K$ 与 $B$ 块 $B_K times B$]\ #tiny[取 $B = 128$，块内全部线程共享复用]],
      new: true, bg: white)
    unit(draw, (3.95, 1.15), (7.45, 2.52),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[第一级截留　片外读取缩减 $B$ 倍]]\
        #tiny[半精度算术强度跃升至 $64$ FLOP/Byte]\
        #tiny[配二级缓存块组重排顺利跨过拐点 156]
      ], bg: white)

    // 3. 线程私有寄存器堆与张量核心
    rect((8.65, 0.85), (13.55, 4.55), radius: 0.12, stroke: 1.0pt + accent, fill: accent.lighten(92%))
    content((11.1, 4.28), text(size: 6.7pt, weight: "bold", fill: accent)[寄存器堆与张量核心（峰值 312 TFLOP/s）])
    unit(draw, (8.9, 2.75), (13.3, 3.88),
      align(center)[
        #small[二维外积微块 $T times T$（如 $8 times 8$）]\
        #tiny[每步只读 $2 T = 16$ 个数，算完 $T^2 = 64$ 次乘加]
      ], new: true, bg: white)
    unit(draw, (8.9, 1.15), (13.3, 2.48),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[第二级截留　32 位部分和驻留不出片]]\
        #tiny[片上共享内存读带宽需求再降 $T = 8$ 倍]\
        #tiny[走完全部 $K / B_K$ 步才将最终结果写回一次]
      ], bg: white)

    // 连接箭头
    line((2.75, 3.35), (3.75, 3.35), stroke: 1.1pt + accent, mark: arrow(accent))
    content((3.25, 3.55), anchor: "south", tiny[#text(fill: accent)[按块搬入]])
    line((7.65, 3.35), (8.65, 3.35), stroke: 1.1pt + accent, mark: arrow(accent))
    content((8.15, 3.55), anchor: "south", tiny[#text(fill: accent)[外积喂数]])
    line((11.1, 0.85), (11.1, 0.35), (1.38, 0.35), (1.38, 0.85),
      stroke: (paint: ink, thickness: 0.85pt, dash: "dashed"), mark: arrow(ink))
    content((6.25, 0.12), tiny[累加完成后的 $B times B$ 输出块仅在尾声写回片外显存一次])
  })
} else if stage == 1 {
  canvas(length: 0.97cm, {
    import draw: *
    // 上半部 同一空间骨架加入乒乓双缓冲与满空屏障（y 从 2.45 到 4.85）
    unit(draw, (0.0, 2.65), (2.35, 4.75),
      align(center)[#small[#text(weight: "bold")[片外显存 HBM]]\ #tiny[异步搬运引擎]\ #tiny[TMA / DMA]])

    rect((3.15, 2.55), (8.85, 4.82), radius: 0.12, stroke: 1.0pt + accent, fill: accent.lighten(95%))
    content((6.0, 4.58), text(size: 6.5pt, weight: "bold", fill: accent)[片上共享内存拆成乒乓双缓冲槽位])

    unit(draw, (3.4, 3.65), (8.6, 4.32),
      align(center)[#small[槽位 0（正供张量核心消费第 $k$ 块）]], new: true, bg: white)
    unit(draw, (3.4, 2.75), (8.6, 3.42),
      align(center)[#small[槽位 1（异步搬运引擎正填入第 $k+1$ 块）]], bg: white)

    unit(draw, (9.65, 2.65), (13.55, 4.75),
      align(center)[
        #small[#text(fill: accent, weight: "bold")[张量核心与寄存器累加]]\
        #tiny[满屏障 full 到齐即开算]\
        #tiny[算完发空屏障 empty 放行覆写]\
        #tiny[下一轮两槽角色原地对调]
      ], new: true)

    line((2.35, 3.08), (3.4, 3.08), stroke: 1.05pt + ink, mark: arrow(ink))
    content((2.75, 2.86), tiny[后台预取])
    line((8.6, 3.98), (9.65, 3.98), stroke: 1.05pt + accent, mark: arrow(accent))
    content((9.25, 4.25), tiny[#text(fill: accent)[前台计算]])

    // 下半部 同比例时间线对照（y 从 0.15 到 2.22）
    let x0 = 1.95
    let w = 1.42
    content((x0 - 0.15, 1.85), anchor: "east", small[#text(fill: warn, weight: "bold")[串行等待]])
    for i in range(3) {
      let s = x0 + i * 2 * w
      rect((s, 1.62), (s + w - 0.05, 2.06), fill: warn.lighten(84%), stroke: 0.6pt + warn)
      content((s + w / 2 - 0.02, 1.84), tiny[#text(fill: warn)[搬块 #i]])
      rect((s + w, 1.62), (s + 2 * w - 0.05, 2.06), fill: accent.lighten(82%), stroke: 0.6pt + accent)
      content((s + 1.5 * w - 0.02, 1.84), tiny[算块 #i])
    }
    content((x0 + 6 * w + 0.12, 1.84), anchor: "west", tiny[#text(fill: warn)[端口与阵列轮流空转]])

    content((x0 - 0.15, 0.78), anchor: "east", small[#text(fill: accent, weight: "bold")[双缓冲流水]])
    for i in range(3) {
      let s = x0 + i * w
      rect((s, 0.88), (s + w - 0.05, 1.28), fill: luma(228), stroke: 0.6pt + ink)
      content((s + w / 2 - 0.02, 1.08), tiny[搬块 #i])
      rect((s + w, 0.38), (s + 2 * w - 0.05, 0.80), fill: accent.lighten(75%), stroke: 0.7pt + accent)
      content((s + 1.5 * w - 0.02, 0.59), tiny[#text(fill: accent, weight: "bold")[算块 #i]])
    }
    line((x0 + 4 * w, 0.25), (x0 + 4 * w, 2.15), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
    content((x0 + 4 * w + 0.15, 0.65), anchor: "west",
      tiny[#text(fill: accent, weight: "bold")[耗时压掉逾三成，搬运完全藏进计算时间]])
  })
} else {
  canvas(length: 0.97cm, {
    import draw: *
    // 同一空间骨架用于复合算子 FlashAttention（N=32768, d=128）
    unit(draw, (0.0, 1.35), (2.55, 4.75),
      align(center)[
        #small[#text(weight: "bold")[片外显存 HBM]]\
        #v(3pt)
        #tiny[$Q, K, V$ 各 8 MiB]\
        #tiny[（$N = 32768, d = 128$）]\
        #v(4pt)
        #tiny[输出 $O$ 仅 8 MiB]
      ])

    rect((3.35, 1.35), (7.35, 4.75), radius: 0.12, stroke: 1.0pt + accent, fill: accent.lighten(95%))
    content((5.35, 4.48), text(size: 6.5pt, weight: "bold", fill: accent)[片上共享内存分块流式驻留])
    unit(draw, (3.6, 3.35), (7.1, 4.18),
      align(center)[#small[查询块 $Q_i$ 常驻片上不动]], new: true, bg: white)
    unit(draw, (3.55, 1.65), (7.15, 3.08),
      align(center)[
        #small[键值块 $K_j, V_j$ 双缓冲流过]\
        #tiny[算完立刻覆写，无需留存历史分数]
      ], bg: white)

    rect((8.15, 1.35), (13.55, 4.75), radius: 0.12, stroke: 1.0pt + accent, fill: accent.lighten(91%))
    content((10.85, 4.48), text(size: 6.5pt, weight: "bold", fill: accent)[寄存器与张量核心在线重缩放递推])
    unit(draw, (8.38, 3.35), (13.32, 4.18),
      align(center)[#small[第一步　算局部点积 $S_(i j) = (Q_i K_j^top) \/ sqrt(d)$]], bg: white)
    unit(draw, (8.38, 2.45), (13.32, 3.22),
      align(center)[#small[第二步　新最大值 $m'$，旧 $ell, tilde(O)$ 乘 $e^(m - m')$]], new: true, bg: white)
    unit(draw, (8.38, 1.55), (13.32, 2.32),
      align(center)[#small[第三步　就地累加 $e^(S_(i j) - m') V_j$，扫完除 $ell$]], new: true, bg: white)

    line((2.55, 3.76), (3.6, 3.76), stroke: 0.95pt + accent, mark: arrow(accent))
    line((2.55, 2.36), (3.6, 2.36), stroke: 0.95pt + ink, mark: arrow(ink))
    line((7.1, 3.76), (8.4, 3.76), stroke: 0.95pt + accent, mark: arrow(accent))
    line((7.1, 2.36), (8.4, 2.36), stroke: 0.95pt + accent, mark: arrow(accent))

    // 底部被砍掉的 2 GiB 往返路径对比
    rect((0.0, 0.15), (13.55, 0.98), radius: 0.1, stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), fill: warn.lighten(94%))
    content((6.78, 0.56),
      tiny[#text(fill: warn, weight: "bold")[被彻底省去的片外往返]　朴素实现须落地单头 $32768^2$ 半精度分数矩阵 $S$ 与概率矩阵 $P$（单张即占 2 GiB，读写超 8 GiB），现零字节落回片外显存])
  })
}
