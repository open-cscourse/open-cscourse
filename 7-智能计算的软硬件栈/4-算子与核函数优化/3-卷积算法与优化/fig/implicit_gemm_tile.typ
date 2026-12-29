// 7.4.3 隐式 GEMM 片上即时坐标反解与逐通道深度卷积原地光环窗口对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左主通道：隐式 GEMM 片上即时坐标换算
  rect((0, 0), (11.20, 5.80), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((5.60, 5.34), anchor: "center", small(text(fill: blue_s)[*隐式 GEMM 片上即时坐标反解（零展开缓冲）*]))

  unit(draw, (0.45, 3.78), (5.25, 4.84),
    tiny[*片外原始输入 $X$* \ 原地保持 $N C_"in" H W$（NHWC）],
    bg: white, c: slt_s, w: 0.8pt)

  unit(draw, (5.95, 3.78), (10.75, 4.84),
    tiny[*片外权重 $W_"mat"$* \ $C_"out" times (C_"in" K_H K_W)$],
    bg: white, c: slt_s, w: 0.8pt)

  line((2.85, 3.78), (2.85, 3.16), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  line((8.35, 3.78), (8.35, 3.16), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  // 片上共享内存与张量核心融合框
  rect((0.40, 1.48), (10.80, 3.12), radius: 0.12, fill: white, stroke: 0.85pt + blue_s)
  unit(draw, (0.68, 1.72), (6.52, 2.88),
    tiny[*片上 SRAM 加载期即时反解与补零* \ 定点魔数商余 $(k_g, n_g) -> (n, h_"in", w_"in", c_"in")$],
    bg: blue_bg, c: blue_s, w: 0.8pt)

  line((6.58, 2.30), (7.12, 2.30), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  unit(draw, (7.18, 1.72), (10.52, 2.88),
    tiny[*硬件张量核心* \ 寄存器分块累加],
    bg: grn_bg, c: grn_s, w: 0.8pt)

  line((5.60, 1.48), (5.60, 1.06), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (2.20, 0.28), (9.00, 1.02),
    tiny[*单次核函数直接写回片外输出 $Y$*],
    bg: grn_bg, c: grn_s, w: 0.8pt)

  // 右侧特例通道：逐通道深度卷积
  rect((11.70, 0), (17.50, 5.80), radius: 0.14, fill: slt_bg, stroke: 0.8pt + org_s)
  content((14.60, 5.34), anchor: "center", small(text(fill: org_s)[*逐通道深度卷积特例*]))

  unit(draw, (12.05, 3.40), (17.15, 4.82),
    tiny[*算术强度退化（$G = C_"in"$）* \ 取消跨通道归约（$M = 1$） \ 降至约 $4.5$ FLOPs/B 访存受限],
    bg: org_bg, c: org_s, w: 0.8pt)

  line((14.60, 3.40), (14.60, 2.80), stroke: 0.85pt + org_s, mark: arrow(org_s))

  unit(draw, (12.05, 1.15), (17.15, 2.75),
    tiny[*原地光环寄存器滑窗核* \ 读 $18 times 18$ 含光环输入块 \ 寄存器行移位算 $16 times 16$ 块],
    bg: grn_bg, c: grn_s, w: 0.8pt)

  content((14.60, 0.56), anchor: "center", tiny(text(fill: slt_s)[绕开 GEMM 避免矩阵乘零]))
})
