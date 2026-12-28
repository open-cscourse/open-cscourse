// 7.4.3 显式 Im2Col 全局显存膨胀与隐式 GEMM 片上即时坐标换算对比。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半边
  rect((0, 0), (6.85, 5.75), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((3.42, 5.40), anchor: "center", text(fill: warn)[*路径一（显式 Im2Col 全局展开 + 通用矩阵乘）*])

  unit(draw, (0.24, 3.88), (2.34, 4.94),
    tiny[*片外输入 $X$* \ 原始体积 \ $N C_"in" H W$],
    new: false, w: 0.8pt)

  line((2.38, 4.41), (3.32, 4.41), stroke: 0.85pt + warn, mark: arrow(warn))
  content((2.85, 4.72), anchor: "center", tiny(text(fill: warn)[显式写回]))

  unit(draw, (3.36, 3.74), (6.60, 5.05),
    tiny[*片外展开矩阵 $"Col"$* \ $(C_"in" K_H K_W) times (N H_"out" W_"out")$ \ #text(fill: warn)[*体积膨胀约 $K_H times K_W$ 倍*]],
    bg: warn.lighten(86%), c: warn, w: 0.9pt)

  unit(draw, (0.24, 2.04), (2.34, 3.12),
    tiny[*片外权重 $W_"mat"$* \ $C_"out" times$ \ $(C_"in" K_H K_W)$],
    new: false, w: 0.8pt)

  line((4.98, 3.74), (4.98, 3.18), stroke: 0.85pt + warn, mark: arrow(warn))
  line((2.38, 2.58), (3.32, 2.58), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (3.36, 1.98), (6.60, 3.15),
    tiny[*标准分块 GEMM 核函数* \ 从片外重读庞大展开矩阵 \ 驱动硬件张量核心完成乘加],
    new: true, w: 0.85pt)

  line((4.98, 1.98), (4.98, 1.48), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (3.36, 0.68), (6.60, 1.45),
    tiny[*片外输出特征图 $Y$* \ $C_"out" times (N H_"out" W_"out")$],
    bg: okc.lighten(90%), c: okc, w: 0.8pt)

  content((3.42, 0.28), anchor: "center", tiny(text(fill: warn)[代价是 $3 times 3$ 核膨胀 9 倍中间显存并多耗一轮全局读写]))

  // 右半边
  rect((7.35, 0), (14.20, 5.75), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((10.77, 5.40), anchor: "center", text(fill: accent)[*路径二（隐式 GEMM 片上即时坐标换算）*])

  unit(draw, (7.60, 3.88), (10.35, 4.94),
    tiny[*片外原始输入 $X$* \ 保持 $N C_"in" H W$ \ *零额外展开缓冲区*],
    new: false, w: 0.8pt)

  unit(draw, (11.10, 3.88), (13.95, 4.94),
    tiny[*片外权重矩阵 $W_"mat"$* \ $C_"out" times (C_"in" K_H K_W)$],
    new: false, w: 0.8pt)

  line((8.98, 3.88), (8.98, 3.34), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.52, 3.88), (12.52, 3.34), stroke: 0.85pt + accent, mark: arrow(accent))

  // 片上融合核函数框
  rect((7.58, 1.62), (13.98, 3.32), radius: 0.10, fill: white, stroke: 0.9pt + accent)
  content((10.78, 3.06), anchor: "center", tiny(text(fill: accent)[*单个隐式 GEMM 核函数内部（片上高速存储与寄存器）*]))

  unit(draw, (7.74, 1.76), (11.12, 2.82),
    tiny[*即时坐标拆解与补零* \ $(n_"g", k_"g") -> (n, h_"in", w_"in", c_"in")$ \ 搬入共享内存时越界直接填零],
    new: true, w: 0.8pt)

  line((11.15, 2.29), (11.50, 2.29), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (11.54, 1.76), (13.82, 2.82),
    tiny[*硬件矩阵单元* \ 满负荷乘累加 \ 异步流水重叠],
    bg: okc.lighten(88%), c: okc, w: 0.8pt)

  line((10.78, 1.62), (10.78, 1.24), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (8.25, 0.58), (13.30, 1.21),
    tiny[*直接写回片外输出 $Y$*（全程单次核函数启动）],
    bg: okc.lighten(90%), c: okc, w: 0.8pt)

  content((10.77, 0.26), anchor: "center", tiny(text(fill: accent)[完整复用 7.4.2 张量核心流水，彻底消除全局展开显存开销]))
})
