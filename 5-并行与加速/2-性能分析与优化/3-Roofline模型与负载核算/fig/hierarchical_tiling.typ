// 5.2.3 多级存储层次 Roofline 与分块矩阵乘右移轨迹及最小块尺寸约束图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半图: H100 多级存储与互连 Roofline
  let ox = 1.00
  let oy = 0.84
  let pw = 6.32   // log10(I) in [-1.0, 4.2], span = 5.2
  let ph = 5.25   // log10(P_gflops) in [2.0, 6.3], span = 4.3
  let lx(li) = ox + ((li + 1.0) / 5.2) * pw
  let ly(lp) = oy + ((lp - 2.0) / 4.3) * ph

  for (li, lbl) in ((-1.0, [$0.1$]), (0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$]), (4.0, [$10^4$])) {
    line((lx(li), oy), (lx(li), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((lx(li), oy - 0.24), anchor: "center", tiny[#lbl])
  }
  for (lp, lbl) in ((2.0, [$10^2$]), (3.0, [$10^3$]), (4.0, [$10^4$]), (5.0, [$10^5$]), (6.0, [$10^6$])) {
    line((ox, ly(lp)), (ox + pw, ly(lp)), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((ox - 0.12, ly(lp)), anchor: "east", tiny[#lbl])
  }

  line((ox, oy), (ox + pw + 0.20, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.20), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.16), anchor: "center", small[各级存储边界计算强度 $I_k$（FLOP/B）])
  content((ox - 0.10, oy + ph + 0.36), anchor: "west", small[吞吐率 $P$（GFLOP/s，H100 多级屋顶线）])

  // 算力平顶 989,000 GFLOP/s (lp = 5.995)
  line((lx(1.477), ly(5.995)), (lx(4.2), ly(5.995)), stroke: 1.35pt + ink)
  content((lx(4.18), ly(6.18)), anchor: "east", tiny[*张量核心峰值 989 TFLOP/s*])

  // 1. L1 / 片上共享内存 33 TB/s (33,000 GB/s -> lb=4.519, ridge li=1.477 -> I*=30)
  line((lx(-1.0), ly(3.519)), (lx(1.477), ly(5.995)), stroke: 1.15pt + okcol)
  content((lx(-0.94), ly(4.12)), anchor: "west", tiny(text(fill: okcol)[*片上 SRAM 33 TB/s*]))

  // 2. L2 缓存 12 TB/s (12,000 GB/s -> lb=4.079, ridge li=1.916 -> I*=82)
  line((lx(-1.0), ly(3.079)), (lx(1.916), ly(5.995)), stroke: 1.15pt + accent)
  content((lx(-0.88), ly(2.85)), anchor: "west", tiny(text(fill: accent)[*L2 12 TB/s*]))

  // 3. HBM3 显存 3.35 TB/s (3,350 GB/s -> lb=3.525, ridge li=2.470 -> I*=295)
  line((lx(-1.0), ly(2.525)), (lx(2.470), ly(5.995)), stroke: 1.25pt + gold)
  content((lx(0.32), ly(3.72)), anchor: "west", tiny(text(fill: gold)[*HBM3 3.35 TB/s*]))

  // 4. PCIe 5.0 x16 互连 64 GB/s (lb=1.806, ridge li=4.189 -> I*=15453)
  line((lx(0.194), ly(2.0)), (lx(4.189), ly(5.995)), stroke: (paint: warn, thickness: 1.1pt, dash: "dashed"))
  content((lx(1.75), ly(3.22)), anchor: "west", tiny(text(fill: warn)[*PCIe 64 GB/s*]))

  // 分块矩阵乘在 HBM 屋顶线上的右移与上移轨迹
  circle((lx(0.0), ly(3.525)), radius: 0.08, fill: warn, stroke: none)
  circle((lx(1.806), ly(5.331)), radius: 0.08, fill: accent, stroke: none)
  circle((lx(2.709), ly(5.90)), radius: 0.09, fill: okcol, stroke: none)
  line((lx(0.08), ly(3.60)), (lx(1.73), ly(5.25)), stroke: 0.9pt + purple, mark: arrow(purple))
  line((lx(1.88), ly(5.39)), (lx(2.63), ly(5.86)), stroke: 0.9pt + purple, mark: arrow(purple))
  content((lx(0.08), ly(3.25)), anchor: "west", tiny(text(fill: warn)[*未分块*]))
  content((lx(1.86), ly(5.16)), anchor: "west", tiny[单级 $b=128$])
  content((lx(2.72), ly(5.58)), anchor: "west", tiny(text(fill: okcol)[*两级分块触顶*]))

  // 右半图: 分块尺寸下界推导卡片 x in [7.84, 14.00] (宽 6.16 cm，每框高 2.06 cm，留足上下边距)
  let rx1 = 7.84
  let rx2 = 14.00

  unit(draw, (rx1, 4.52), (rx2, 6.62),
    align(center)[#text(fill: accent)[*固定输出块 $C$ 的 $b times b$ 矩阵分块法则*] \ #v(1.5pt)
      #tiny[每步从下级存储搬入 $A$ 块与 $B$ 块共 $2 s b^2$ 字节 \ 在片上执行 $2 b^3$ 次乘加，计算强度 $I(b) = b \/ s$ \ 越过平衡点 $I^*$ 需最小块宽 $b_"min" = ceil(s dot I^*)$ \ 片上驻留三块需容量 $M_"min" = 3 s b_"min"^2 = 3 s^3 (I^*)^2$]],
    new: true, w: 0.85pt)

  unit(draw, (rx1, 2.30), (rx2, 4.36),
    align(center)[#text(fill: okcol)[*16 核双精度 CPU（$s = 8$ B，$I^* approx 15.4$）*] \ #v(1.5pt)
      #tiny[最小块宽 $b_"min" = ceil(8 times 15.36) = 123$（常取 $128$） \ 三块驻留容量 $3 times 8 times 128^2 = 384$ KiB \ 超出单核 L1（$32$ 至 $48$ KiB），恰好装入单核 L2 \ 配合寄存器微核两级分块即可触及算力平顶]],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  unit(draw, (rx1, 0.08), (rx2, 2.14),
    align(center)[#text(fill: gold)[*H100 半精度加速器（$s = 2$ B，$I^* approx 295$）*] \ #v(1.5pt)
      #tiny[直跨 HBM 平衡点需 $b_"min" = 591$，三块占 $2.10$ MB \ 远超单个流多处理器片上 SRAM（$228$ KiB） \ 解法为片上跑 $128 times 128$ 子块跨过 L2 平衡点（$82$）\ 再靠 $50$ MB 共享 L2 跨核复用宏块跨过 HBM 平衡点]],
    bg: gold.lighten(92%), c: gold, w: 0.8pt)
})
