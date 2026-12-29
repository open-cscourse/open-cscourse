// 6.2.3 核化线性注意力结合律右结合状态递推与门控增量网络 Gated DeltaNet 正交擦写图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：核化线性注意力结合律翻转
  content((3.90, 6.10), anchor: "center", text(fill: blue-s, weight: "bold")[核化线性注意力结合律改写])
  bnode(draw, (0.30, 4.40), (7.50, 5.55),
    [左结合 $(Q K^top) V$ 需显式算 $N times N$ 相关性],
    fill: orange-f, stroke-c: orange-s)
  line((3.90, 4.40), (3.90, 3.70), stroke: 0.75pt + blue-s, mark: arr(blue-s))

  bnode(draw, (0.30, 2.15), (7.50, 3.70),
    [非负核映射右结合 $phi(Q)(phi(K)^top V)$ \ 累加固定状态 $S_t = S_(t-1) + phi(k_t) v_t^top$],
    fill: blue-f, stroke-c: blue-s)
  line((3.90, 2.15), (3.90, 1.50), stroke: 0.75pt + slate-s, mark: arr(slate-s))

  bnode(draw, (0.30, 0.35), (7.50, 1.50),
    [解码单步 $O(d_h d_v)$，无擦除叠加易串扰],
    fill: slate-f, stroke-c: slate-s)

  // 右侧：Gated DeltaNet 正交擦除与增量写入
  content((13.10, 6.10), anchor: "center", text(fill: green-s, weight: "bold")[门控增量法则正交擦写回路])
  bnode(draw, (8.70, 4.35), (12.70, 5.55),
    [旧状态矩阵 \ $S_(t-1) in RR^(d_h times d_v)$],
    fill: slate-f, stroke-c: slate-s)
  bnode(draw, (13.40, 4.35), (17.50, 5.55),
    [新键值与门控 \ $k_t, v_t, alpha_t, beta_t$],
    fill: blue-f, stroke-c: blue-s)

  bnode(draw, (8.70, 2.25), (17.50, 3.65),
    [定向正交擦除键方向旧记忆 \ $tilde(S)_t = alpha_t S_(t-1) (I - beta_t k_t k_t^top)$],
    fill: orange-f, stroke-c: orange-s)
  line((10.70, 4.35), (10.70, 3.65), stroke: 0.75pt + slate-s, mark: arr(slate-s))
  line((15.45, 4.35), (15.45, 3.65), stroke: 0.75pt + blue-s, mark: arr(blue-s))

  bnode(draw, (8.70, 0.35), (17.50, 1.60),
    [写入新绑定残差 $S_t = tilde(S)_t + beta_t k_t v_t^top$],
    fill: green-f, stroke-c: green-s)
  line((13.10, 2.25), (13.10, 1.60), stroke: 0.75pt + green-s, mark: arr(green-s))
})
