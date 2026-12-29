// FP8 双格式与微缩放块浮点 MXFP4 的位域划分及共享块指数结构。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.20, 6.40), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((8.60, 5.92), anchor: "center", small[*低比特浮点 FP8 双格式与微缩放块浮点 MXFP4 位域结构*])

  // 第 1 行：FP8 E4M3
  content((0.36, 4.72), anchor: "west", small[*FP8 E4M3*])
  unit(draw, (2.45, 4.24), (3.85, 5.20), tiny[符号 \ 1 位], bg: slt_bg, c: slt_s, w: 0.75pt)
  unit(draw, (3.95, 4.24), (7.65, 5.20), tiny[指数 E（4 位）], bg: blue_bg, c: blue_s, w: 0.75pt)
  unit(draw, (7.75, 4.24), (10.85, 5.20), tiny[尾数 M（3 位）], bg: grn_bg, c: grn_s, w: 0.75pt)
  unit(draw, (11.20, 4.24), (16.84, 5.20), tiny[尾数精度高，承载前向权重与激活], bg: white, c: blue_s, w: 0.75pt)

  // 第 2 行：FP8 E5M2
  content((0.36, 3.24), anchor: "west", small[*FP8 E5M2*])
  unit(draw, (2.45, 2.76), (3.85, 3.72), tiny[符号 \ 1 位], bg: slt_bg, c: slt_s, w: 0.75pt)
  unit(draw, (3.95, 2.76), (8.55, 3.72), tiny[指数 E（5 位）], bg: org_bg, c: org_s, w: 0.75pt)
  unit(draw, (8.65, 2.76), (10.85, 3.72), tiny[尾数（2 位）], bg: grn_bg, c: grn_s, w: 0.75pt)
  unit(draw, (11.20, 2.76), (16.84, 3.72), tiny[动态范围对齐 FP16，承载反向梯度], bg: white, c: org_s, w: 0.75pt)

  // 第 3 行：MXFP4 微缩放块（1 个 E8M0 + 32 个 E2M1）
  content((0.36, 1.34), anchor: "west", small[*MXFP4 块*])
  unit(draw, (2.45, 0.56), (5.85, 2.12),
    tiny[*共享块指数 E8M0* \ 8 位纯二次幂尺度], bg: org_bg, c: org_s, w: 0.85pt)
  line((5.85, 1.34), (6.35, 1.34), stroke: 0.85pt + org_s, mark: arrow(org_s))
  unit(draw, (6.35, 0.56), (10.85, 2.12),
    tiny[*32 个微浮点 E2M1* \ 1 符号 2 指数 1 尾数], bg: blue_bg, c: blue_s, w: 0.85pt)
  unit(draw, (11.20, 0.56), (16.84, 2.12),
    tiny[均摊每元素 4.25 位 \ 矩阵核内对齐指数归约], bg: white, c: grn_s, w: 0.8pt)
})
