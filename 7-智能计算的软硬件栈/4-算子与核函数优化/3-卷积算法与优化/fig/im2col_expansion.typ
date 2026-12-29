// 7.4.3 朴素七重循环跨步跳跃访存与显式 Im2Col 片外显存膨胀对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左卡片：朴素七重循环微架构失配
  rect((0, 0), (8.00, 5.50), radius: 0.14, fill: slt_bg, stroke: 0.8pt + org_s)
  content((4.00, 5.04), anchor: "center", small(text(fill: org_s)[*朴素七重循环跳跃访存与失配*]))

  unit(draw, (0.40, 3.05), (7.60, 4.45),
    tiny[*NCHW 跨行跨通道跳跃* \ 换行跨步 $W$，换通道跨 $H times W$ \ 重叠像素逐出缓存，重复读 $K_H K_W$ 次],
    bg: org_bg, c: org_s, w: 0.8pt)

  unit(draw, (0.40, 1.35), (7.60, 2.75),
    tiny[*短通道与矩阵单元失配* \ 首层 $C_"in" = 3$ 难对齐张量核心分块 \ 内层越界分支打断指令流水],
    bg: white, c: org_s, w: 0.8pt)

  content((4.00, 0.62), anchor: "center", tiny(text(fill: slt_s)[算术强度高但实测吞吐受限]))

  // 右卡片：显式 Im2Col 矩阵乘归约与空间膨胀
  rect((8.50, 0), (17.50, 5.50), radius: 0.14, fill: slt_bg, stroke: 0.8pt + blue_s)
  content((13.00, 5.04), anchor: "center", small(text(fill: blue_s)[*显式 Im2Col 稠密归约与显存膨胀*]))

  unit(draw, (8.85, 3.38), (11.75, 4.48),
    tiny[*片外输入 $X$* \ $N C_"in" H W$],
    bg: white, c: slt_s, w: 0.8pt)

  line((11.82, 3.93), (12.65, 3.93), stroke: 0.85pt + org_s, mark: arrow(org_s))
  content((12.23, 4.26), anchor: "center", tiny(text(fill: org_s)[复制]))

  unit(draw, (12.72, 3.26), (17.15, 4.60),
    tiny[*片外展开矩阵 $"Col"$* \ $(C_"in" K_H K_W) times (N H_"out" W_"out")$ \ #text(fill: org_s)[膨胀约 $K_H times K_W$ 倍]],
    bg: org_bg, c: org_s, w: 0.85pt)

  unit(draw, (8.85, 1.55), (11.75, 2.68),
    tiny[*权重矩阵 $W_"mat"$* \ $C_"out" times (C_"in" K_H K_W)$],
    bg: blue_bg, c: blue_s, w: 0.8pt)

  line((14.93, 3.26), (14.93, 2.72), stroke: 0.85pt + org_s, mark: arrow(org_s))
  line((11.82, 2.11), (12.65, 2.11), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  unit(draw, (12.72, 1.55), (17.15, 2.68),
    tiny[*7.4.2 稠密分块 GEMM* \ 满速驱动张量核心得 $Y$],
    bg: grn_bg, c: grn_s, w: 0.85pt)

  content((13.00, 0.62), anchor: "center", tiny(text(fill: org_s)[$3 times 3$ 核膨胀 9 倍显存并多耗一轮读写]))
})
