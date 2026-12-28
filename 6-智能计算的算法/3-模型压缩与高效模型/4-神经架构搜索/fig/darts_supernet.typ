// 6.3.4 离散边独立训练、DARTS 连续松弛与单路径权重共享超网对比。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 4.34
  let gap = 0.59

  // 三个对比面板外框
  let panels = (
    (0 * (pw + gap), [*（a）离散采样独立训练*], ink),
    (1 * (pw + gap), [*（b）DARTS 连续混合边*], accent),
    (2 * (pw + gap), [*（c）单路径共享超网*], ok_col),
  )
  for (px, ptitle, pcol) in panels {
    rect((px, 0.10), (px + pw, 5.55), radius: 0.12, fill: pcol.lighten(95%), stroke: 0.85pt + pcol)
    content((px + pw / 2, 5.22), anchor: "center", small(text(fill: pcol)[#ptitle]))
  }

  // (a) 离散采样
  let x0 = 0.0
  circle((x0 + 0.75, 3.55), radius: 0.34, fill: white, stroke: 0.85pt + ink)
  content((x0 + 0.75, 3.55), anchor: "center", small[$x_i$])
  circle((x0 + 3.59, 3.55), radius: 0.34, fill: white, stroke: 0.85pt + ink)
  content((x0 + 3.59, 3.55), anchor: "center", small[$x_j$])

  line((x0 + 1.07, 3.72), (x0 + 2.17, 4.45), (x0 + 3.27, 3.72), stroke: 1.3pt + warn, mark: arrow(warn))
  content((x0 + 2.17, 4.67), anchor: "center", tiny(text(fill: warn)[*选中 `Conv 3x3`*]))
  line((x0 + 1.09, 3.55), (x0 + 3.23, 3.55), stroke: (paint: ink.lighten(45%), thickness: 0.7pt, dash: "dashed"), mark: arrow(ink.lighten(45%)))
  content((x0 + 2.17, 3.75), anchor: "center", tiny[`Conv 5x5`])
  line((x0 + 1.07, 3.38), (x0 + 2.17, 2.65), (x0 + 3.27, 3.38), stroke: (paint: ink.lighten(45%), thickness: 0.7pt, dash: "dashed"), mark: arrow(ink.lighten(45%)))
  content((x0 + 2.17, 2.43), anchor: "center", tiny[`Skip` 跳连])

  unit(draw, (x0 + 0.25, 0.32), (x0 + pw - 0.25, 1.98),
    align(center)[#tiny[控制器或进化种群采样离散子网 \ 每个子网从零初始化独立完整训练 \ 显存开销 $O(1)$，算力开销数千卡天 \ 奖励不可微，依赖黑盒策略更新]],
    bg: white, c: ink.lighten(30%), w: 0.7pt)

  // (b) DARTS 连续松弛
  let x1 = pw + gap
  circle((x1 + 0.75, 3.55), radius: 0.34, fill: white, stroke: 0.85pt + accent)
  content((x1 + 0.75, 3.55), anchor: "center", small[$x_i$])
  circle((x1 + 3.59, 3.55), radius: 0.34, fill: white, stroke: 0.85pt + accent)
  content((x1 + 3.59, 3.55), anchor: "center", small[$overline(o)(x_i)$])

  line((x1 + 1.07, 3.72), (x1 + 2.17, 4.45), (x1 + 3.27, 3.72), stroke: 1.5pt + accent, mark: arrow(accent))
  content((x1 + 2.17, 4.67), anchor: "center", tiny(text(fill: accent)[$p_1 = 0.62$ `Conv 3x3`]))
  line((x1 + 1.09, 3.55), (x1 + 3.23, 3.55), stroke: 0.9pt + accent, mark: arrow(accent))
  content((x1 + 2.17, 3.76), anchor: "center", tiny(text(fill: accent)[$p_2 = 0.25$ `Conv 5x5`]))
  line((x1 + 1.07, 3.38), (x1 + 2.17, 2.65), (x1 + 3.27, 3.38), stroke: 0.75pt + accent, mark: arrow(accent))
  content((x1 + 2.17, 2.43), anchor: "center", tiny(text(fill: accent)[$p_3 = 0.13$ `Skip`]))

  unit(draw, (x1 + 0.25, 0.32), (x1 + pw - 0.25, 1.98),
    align(center)[#tiny[$overline(o)(x) = sum_o "Softmax"(alpha)_o dot o(x)$ \ 训练集更权重 $w$，验证集更架构 $alpha$ \ 全分支驻留致显存膨胀 $|cal(O)|$ 倍 \ 后期易发生跳连坍塌与离散鸿沟]],
    bg: white, c: accent, w: 0.7pt)

  // (c) 单路径共享超网 (SPOS / ProxylessNAS)
  let x2 = 2 * (pw + gap)
  circle((x2 + 0.75, 3.55), radius: 0.34, fill: white, stroke: 0.85pt + ok_col)
  content((x2 + 0.75, 3.55), anchor: "center", small[$x_i$])
  circle((x2 + 3.59, 3.55), radius: 0.34, fill: white, stroke: 0.85pt + ok_col)
  content((x2 + 3.59, 3.55), anchor: "center", small[$x_j$])

  line((x2 + 1.07, 3.72), (x2 + 2.17, 4.45), (x2 + 3.27, 3.72), stroke: (paint: grey.darken(35%), thickness: 0.75pt, dash: "dashed"), mark: arrow(grey.darken(35%)))
  content((x2 + 2.17, 4.67), anchor: "center", tiny[共享权重（本步休眠）])
  line((x2 + 1.09, 3.55), (x2 + 3.23, 3.55), stroke: 1.5pt + ok_col, mark: arrow(ok_col))
  content((x2 + 2.17, 3.78), anchor: "center", tiny(text(fill: ok_col)[*本步激活单条路径*]))
  line((x2 + 1.07, 3.38), (x2 + 2.17, 2.65), (x2 + 3.27, 3.38), stroke: (paint: grey.darken(35%), thickness: 0.75pt, dash: "dashed"), mark: arrow(grey.darken(35%)))
  content((x2 + 2.17, 2.43), anchor: "center", tiny[共享权重（本步休眠）])

  unit(draw, (x2 + 0.25, 0.32), (x2 + pw - 0.25, 1.98),
    align(center)[#tiny[全部候选子网嵌入同一超网共享参数 \ 每步仅采样单路径或双路径载入显存 \ 显存回落至 $O(1)$，支持大图无代理 \ 解耦超网训练与后续硬件约束寻优]],
    bg: white, c: ok_col, w: 0.7pt)
})
