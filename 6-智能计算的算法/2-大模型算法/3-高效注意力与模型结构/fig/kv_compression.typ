// 6.2.3 标准多头注意力 MHA、分组查询注意力 GQA 与多头潜注意力 MLA 键值缓存结构对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 4.38
  let gap = 0.43
  // 总宽 3 * 4.38 + 2 * 0.43 = 14.00 cm

  // ---------------- 面板 (a) MHA ----------------
  let x0 = 0.0
  rect((x0, 0.0), (x0 + pw, 5.48), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((x0 + pw / 2, 5.14), anchor: "center", small[*（a）多头注意力 MHA*])

  content((x0 + 0.50, 4.30), anchor: "center", tiny[*查询*])
  content((x0 + 0.50, 3.05), anchor: "center", tiny[*键* $K$])
  content((x0 + 0.50, 1.95), anchor: "center", tiny[*值* $V$])
  for i in range(4) {
    let cx = x0 + 1.26 + i * 0.76
    unit(draw, (cx - 0.28, 4.02), (cx + 0.28, 4.56), tiny[$q_#(i+1)$], bg: grey, w: 0.65pt)
    unit(draw, (cx - 0.28, 2.77), (cx + 0.28, 3.31), tiny[$k_#(i+1)$], bg: warn.lighten(88%), c: warn, w: 0.65pt)
    unit(draw, (cx - 0.28, 1.67), (cx + 0.28, 2.21), tiny[$v_#(i+1)$], bg: warn.lighten(88%), c: warn, w: 0.65pt)
    line((cx, 4.02), (cx, 3.31), stroke: 0.65pt + ink, mark: arrow(ink))
    line((cx, 2.77), (cx, 2.21), stroke: 0.55pt + warn)
  }
  unit(draw, (x0 + 0.20, 0.22), (x0 + pw - 0.20, 1.38),
    tiny[逐头独立缓存全部键值向量 \ 单层每词元缓存 $2 n_h d_h$ 元素 \ 显存容量与解码带宽压力最高],
    bg: warn.lighten(93%), c: warn, w: 0.7pt)

  // ---------------- 面板 (b) GQA / MQA ----------------
  let x1 = pw + gap
  rect((x1, 0.0), (x1 + pw, 5.48), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((x1 + pw / 2, 5.14), anchor: "center", small[*（b）分组查询注意力 GQA*])

  content((x1 + 0.50, 4.30), anchor: "center", tiny[*查询*])
  content((x1 + 0.50, 3.05), anchor: "center", tiny[*共享键*])
  content((x1 + 0.50, 1.95), anchor: "center", tiny[*共享值*])
  for i in range(4) {
    let cx = x1 + 1.26 + i * 0.76
    unit(draw, (cx - 0.28, 4.02), (cx + 0.28, 4.56), tiny[$q_#(i+1)$], bg: grey, w: 0.65pt)
  }
  for g in range(2) {
    let gx = x1 + 1.64 + g * 1.52
    unit(draw, (gx - 0.56, 2.77), (gx + 0.56, 3.31), tiny[$k_#(g+1)$], new: true, w: 0.7pt)
    unit(draw, (gx - 0.56, 1.67), (gx + 0.56, 2.21), tiny[$v_#(g+1)$], new: true, w: 0.7pt)
    line((gx - 0.38, 4.02), (gx - 0.14, 3.31), stroke: 0.65pt + accent, mark: arrow(accent))
    line((gx + 0.38, 4.02), (gx + 0.14, 3.31), stroke: 0.65pt + accent, mark: arrow(accent))
    line((gx, 2.77), (gx, 2.21), stroke: 0.6pt + accent)
  }
  unit(draw, (x1 + 0.20, 0.22), (x1 + pw - 0.20, 1.38),
    tiny[每组查询头共享一对键值头 \ $n_(k v) = 1$ 时退化为多查询 MQA \ 单层每词元缓存降至 $2 n_(k v) d_h$],
    new: true, w: 0.7pt)

  // ---------------- 面板 (c) MLA ----------------
  let x2 = 2 * (pw + gap)
  rect((x2, 0.0), (x2 + pw, 5.48), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((x2 + pw / 2, 5.14), anchor: "center", small(text(fill: accent)[*（c）多头潜注意力 MLA*]))
  content((x2 + pw / 2, 4.74), anchor: "center", tiny[吸收查询头 $tilde(q)_1 dots tilde(q)_4$ 直读潜空间])

  for i in range(4) {
    let cx = x2 + 0.72 + i * 0.98
    unit(draw, (cx - 0.34, 4.02), (cx + 0.34, 4.52), tiny[$tilde(q)_#(i+1)$], bg: grey, w: 0.65pt)
  }
  unit(draw, (x2 + 0.22, 2.48), (x2 + 2.72, 3.36),
    tiny[*共享潜向量* $c_t^(K V)$ \ 联合压缩键值],
    new: true, w: 0.85pt)
  unit(draw, (x2 + 2.88, 2.48), (x2 + pw - 0.20, 3.36),
    tiny[*位置键* \ $k_t^R$],
    bg: gold.lighten(88%), c: gold, w: 0.8pt)

  for i in range(4) {
    let cx = x2 + 0.72 + i * 0.98
    line((cx, 4.02), (x2 + 1.47, 3.36), stroke: 0.6pt + accent, mark: arrow(accent))
    line((cx, 4.02), (x2 + 3.53, 3.36), stroke: (paint: gold, thickness: 0.55pt, dash: "dashed"))
  }

  unit(draw, (x2 + 0.20, 1.60), (x2 + pw - 0.20, 2.22),
    tiny[矩阵吸收 $W^(U K), W^(U V)$ 免显式解压],
    bg: grey.lighten(35%), c: ink.lighten(30%), w: 0.65pt)

  unit(draw, (x2 + 0.20, 0.22), (x2 + pw - 0.20, 1.38),
    tiny[保持全头表达力且极度压缩缓存 \ 单层每词元仅存 $d_c + d_h^R$ 元素 \ 缓存较 MHA 缩减数十倍以上],
    new: true, w: 0.8pt)
})
