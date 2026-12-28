// 5.2.3 双对数坐标经典与多层天花板 Roofline 模型及双平台算子落点对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  let ox = 1.12
  let oy = 0.82
  let pw = 7.35   // log10(I) in [-2.0, 3.5], span = 5.5
  let ph = 5.10   // log10(P_gflops) in [0.0, 6.3], span = 6.3
  let lx(li) = ox + ((li + 2.0) / 5.5) * pw
  let ly(lp) = oy + (lp / 6.3) * ph

  // 网格与刻度
  let x_ticks = ((-2.0, [$10^(-2)$]), (-1.0, [$10^(-1)$]), (0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$]))
  for (li, lbl) in x_ticks {
    line((lx(li), oy), (lx(li), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((lx(li), oy - 0.25), anchor: "center", tiny[#lbl])
  }
  let y_ticks = ((0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$]), (4.0, [$10^4$]), (5.0, [$10^5$]), (6.0, [$10^6$]))
  for (lp, lbl) in y_ticks {
    line((ox, ly(lp)), (ox + pw, ly(lp)), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((ox - 0.14, ly(lp)), anchor: "east", tiny[#lbl])
  }

  // 坐标轴
  line((ox, oy), (ox + pw + 0.22, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.22), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.16), anchor: "center", small[计算强度 $I = W \/ Q$（FLOP/B，对数刻度）])
  content((ox - 0.10, oy + ph + 0.36), anchor: "west", small[可达吞吐率 $P$（GFLOP/s，对数刻度）])

  // 平台 1: H100 SXM BF16 (P = 989,000 GFLOP/s -> lp=5.995, B = 3350 GB/s -> lb=3.525, I* = 295.2 -> li=2.470)
  line((lx(-2.0), ly(1.525)), (lx(2.470), ly(5.995)), (lx(3.5), ly(5.995)), stroke: 1.35pt + gold)
  line((lx(2.470), oy), (lx(2.470), ly(5.995)), stroke: (paint: gold, thickness: 0.65pt, dash: "dashed"))
  circle((lx(2.470), ly(5.995)), radius: 0.08, fill: gold, stroke: none)
  content((lx(2.42), ly(6.18)), anchor: "east", tiny(text(fill: gold)[*H100 BF16 平顶 989 TFLOP/s*（$I^* approx 295$）]))
  content((lx(-1.90), ly(2.26)), anchor: "west", tiny(text(fill: gold)[HBM3 3.35 TB/s]))

  // H100 非张量核心 FP32 子天花板 (67,000 GFLOP/s -> lp=4.826, meets HBM at li=1.301)
  line((lx(1.301), ly(4.826)), (lx(3.5), ly(4.826)), stroke: (paint: gold.lighten(15%), thickness: 0.8pt, dash: "dotted"))
  content((lx(3.46), ly(4.58)), anchor: "east", tiny(text(fill: gold)[无张量核心 FP32 顶 67 TFLOP/s]))

  // 平台 2: 16 核 FP64 CPU (P = 1536 GFLOP/s -> lp=3.186, B = 100 GB/s -> lb=2.0, I* = 15.36 -> li=1.186)
  line((lx(-2.0), ly(0.0)), (lx(1.186), ly(3.186)), (lx(3.5), ly(3.186)), stroke: 1.30pt + accent)
  line((lx(1.186), oy), (lx(1.186), ly(3.186)), stroke: (paint: accent, thickness: 0.65pt, dash: "dashed"))
  circle((lx(1.186), ly(3.186)), radius: 0.08, fill: accent, stroke: none)
  content((lx(3.48), ly(3.44)), anchor: "east", tiny(text(fill: accent)[*16 核 CPU 顶 1.54 TFLOP/s*（$I^* approx 15.4$）]))
  content((lx(-1.38), ly(0.32)), anchor: "west", tiny(text(fill: accent)[DRAM 100 GB/s]))

  // CPU 单核 SIMD 子天花板 (96 GFLOP/s -> lp=1.982, meets DRAM at li=-0.018)
  line((lx(-0.018), ly(1.982)), (lx(3.5), ly(1.982)), stroke: (paint: accent.lighten(15%), thickness: 0.8pt, dash: "dotted"))
  content((lx(3.46), ly(1.74)), anchor: "east", tiny(text(fill: accent)[单核 SIMD 顶 96 GFLOP/s]))

  // 典型算子落点
  // 1. FP64 VecAdd (I=1/24 -> li=-1.380, P=4.17 -> lp=0.620)
  circle((lx(-1.380), ly(0.620)), radius: 0.085, fill: warn, stroke: 0.6pt + white)
  content((lx(-1.30), ly(0.95)), anchor: "west", tiny(text(fill: warn)[*向量加* $I=1\/24$]))

  // 2. BF16 单请求解码 / GEMV (I=1.0 -> li=0.0, P=3350 -> lp=3.525)
  circle((lx(0.0), ly(3.525)), radius: 0.085, fill: warn, stroke: 0.6pt + white)
  content((lx(-0.10), ly(3.82)), anchor: "east", tiny(text(fill: warn)[*解码 B=1*（3.35T）]))

  // 3. BF16 批解码 B=64 (I=64 -> li=1.806, P=214400 -> lp=5.331)
  circle((lx(1.806), ly(5.331)), radius: 0.085, fill: purple, stroke: 0.6pt + white)
  content((lx(1.70), ly(5.48)), anchor: "east", tiny(text(fill: purple)[*批解码 B=64*]))

  // 4. CPU FP64 分块 GEMM (I=85.3 -> li=1.931, P=1380 -> lp=3.140)
  circle((lx(1.931), ly(2.96)), radius: 0.085, fill: okcol, stroke: 0.6pt + white)
  content((lx(2.00), ly(2.68)), anchor: "west", tiny(text(fill: okcol)[*CPU 矩阵乘*]))

  // 5. H100 BF16 预填充 / 大 GEMM (I=682 -> li=2.834, P=820000 -> lp=5.914)
  circle((lx(2.834), ly(5.86)), radius: 0.085, fill: okcol, stroke: 0.6pt + white)
  content((lx(2.98), ly(5.54)), anchor: "center", tiny(text(fill: okcol)[*预填充与大 GEMM*]))

  // 右侧机理卡片区 x in [8.80, 14.00] (宽 5.20 cm，每行最多 18 汉字)
  let rx1 = 8.80
  let rx2 = 14.00

  unit(draw, (rx1, 4.44), (rx2, 6.26),
    align(center)[#text(fill: warn)[*斜线区（$I < I^*$，带宽受限）*] \ #v(2pt)
      #tiny[双对数斜率为 $1$，上限 $P <= I times B_"peak"$ \ 向量加与单请求解码贴合斜线 \ 仅缩减访存字节 $Q$（右移）可提速]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (rx1, 2.32), (rx2, 4.24),
    align(center)[#text(fill: gold)[*平衡点演化（$I^* = P_"peak" \/ B_"peak"$）*] \ #v(2pt)
      #tiny[16 核双精度服务器 $I^* approx 15.4$ FLOP/B \ H100 半精度张量核心 $I^* approx 295$ FLOP/B \ 算力增速远超带宽令门槛抬升近二十倍]],
    bg: gold.lighten(92%), c: gold, w: 0.8pt)

  unit(draw, (rx1, 0.18), (rx2, 2.12),
    align(center)[#text(fill: okcol)[*平顶区（$I >= I^*$，算力受限）*] \ #v(2pt)
      #tiny[大矩阵乘与预填充越过平衡点 \ 需逐层打开指令并行、SIMD 或张量核心 \ 消除分层子天花板（上移）方可触顶]],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)
})
