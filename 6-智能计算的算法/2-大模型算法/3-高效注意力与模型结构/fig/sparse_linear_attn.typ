// 6.2.3 全因果注意力、滑动窗口加全局汇聚稀疏注意力与核化线性注意力对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 4.38
  let gap = 0.43
  let cs = 0.38

  // ---------------- 面板 (a) 标准因果全注意力 ----------------
  let x0 = 0.0
  rect((x0, 0.0), (x0 + pw, 5.48), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((x0 + pw / 2, 5.14), anchor: "center", small[*（a）标准因果全注意力*])

  let gx0 = x0 + (pw - 6 * cs) / 2
  let gy0 = 2.28
  content((x0 + pw / 2, 4.70), anchor: "center", tiny[显式计算下三角 $N times N$ 相关性])
  for r in range(6) {
    for c in range(6) {
      let px = gx0 + c * cs
      let py = gy0 + (5 - r) * cs
      let active = c <= r
      rect((px, py), (px + cs - 0.03, py + cs - 0.03),
        fill: if active { warn.lighten(78%) } else { grey.lighten(55%) },
        stroke: 0.45pt + (if active { warn } else { ink.lighten(65%) }))
    }
  }
  content((x0 + pw / 2, 1.92), anchor: "center", tiny[左结合 $((Q K^top) V)$])
  unit(draw, (x0 + 0.20, 0.22), (x0 + pw - 0.20, 1.56),
    tiny[任意历史位置均精确成对内积 \ 预填充算力随长度呈 $O(N^2 d)$ \ 超长上下文计算开销急剧膨胀],
    bg: warn.lighten(93%), c: warn, w: 0.7pt)

  // ---------------- 面板 (b) 局部窗口加全局汇聚稀疏 ----------------
  let x1 = pw + gap
  rect((x1, 0.0), (x1 + pw, 5.48), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((x1 + pw / 2, 5.14), anchor: "center", small[*（b）窗口加汇聚稀疏注意力*])

  let gx1 = x1 + (pw - 6 * cs) / 2
  content((x1 + pw / 2, 4.70), anchor: "center", tiny[首列全局汇聚 + 对角局部窗口])
  for r in range(6) {
    for c in range(6) {
      let px = gx1 + c * cs
      let py = gy0 + (5 - r) * cs
      let is_sink = (c == 0 and c <= r)
      let is_win = (c <= r and (r - c) <= 1 and c > 0)
      let fill_c = if is_sink { gold.lighten(70%) } else if is_win { accent.lighten(78%) } else { grey.lighten(60%) }
      let str_c = if is_sink { gold } else if is_win { accent } else { ink.lighten(68%) }
      rect((px, py), (px + cs - 0.03, py + cs - 0.03), fill: fill_c, stroke: 0.45pt + str_c)
    }
  }
  content((x1 + pw / 2, 1.92), anchor: "center", tiny[黄格为汇聚词元，青格为近邻窗口])
  unit(draw, (x1 + 0.20, 0.22), (x1 + pw - 0.20, 1.56),
    tiny[跳过窗口外非关键历史分块 \ 叠加多层感受野逐层向外扩张 \ 算力降至线性 $O(N (w + g) d)$],
    new: true, w: 0.7pt)

  // ---------------- 面板 (c) 核特征映射线性注意力 ----------------
  let x2 = 2 * (pw + gap)
  rect((x2, 0.0), (x2 + pw, 5.48), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((x2 + pw / 2, 5.14), anchor: "center", small(text(fill: accent)[*（c）核化结合律线性注意力*]))
  content((x2 + pw / 2, 4.70), anchor: "center", tiny[右结合 $phi(Q) (phi(K)^top V)$ 免 $N times N$])

  unit(draw, (x2 + 0.25, 3.68), (x2 + 1.92, 4.34), tiny[$phi(K)^top$ \ $(d_h times N)$], bg: grey, w: 0.65pt)
  content((x2 + 2.19, 4.01), anchor: "center", small[$times$])
  unit(draw, (x2 + 2.46, 3.68), (x2 + 4.13, 4.34), tiny[$V$ \ $(N times d_v)$], bg: grey, w: 0.65pt)

  line((x2 + 2.19, 3.64), (x2 + 2.19, 3.24), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (x2 + 0.24, 2.38), (x2 + pw - 0.24, 3.20),
    tiny[*固定状态矩阵* $S_t in RR^(d_h times d_v)$ \ $S_t = S_(t-1) + phi(k_t) v_t^top$],
    new: true, w: 0.85pt)

  content((x2 + pw / 2, 1.92), anchor: "center", tiny[查询读取 $phi(q_t)^top S_t$ 为 $O(d_h d_v)$])
  unit(draw, (x2 + 0.20, 0.22), (x2 + pw - 0.20, 1.56),
    tiny[训练复杂度线性化为 $O(N d d_h)$ \ 解码仅维护常数大小矩阵状态 \ 受限于固定秩上限存在检索损耗],
    new: true, w: 0.8pt)
})
