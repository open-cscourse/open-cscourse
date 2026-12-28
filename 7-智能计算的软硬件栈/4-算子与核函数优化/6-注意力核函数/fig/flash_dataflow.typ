// 标准注意力 O(N^2) 显存往返与 FlashAttention 片上分块在线重缩放数据流对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 左栏 标准三步注意力（框宽 6.20 cm，每行严格 <= 20 汉字）
  rect((0, 0.55), (6.80, 7.05), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((3.40, 6.70), anchor: "center", text(fill: warn)[*标准注意力（$N times N$ 矩阵往返显存）*])

  unit(draw, (0.30, 5.25), (6.50, 6.35),
    tiny[*片外高带宽显存（HBM）*\ 存放 $Q, K, V, O$（各 $N times d$）\ 以及巨型中间矩阵 $S, P$（各 $N times N$）],
    bg: white, c: warn, w: 0.8pt)

  unit(draw, (0.30, 3.80), (6.50, 4.92),
    tiny[*第一步（计算分数并写回显存）*\ 读取 $Q, K$ 算出 $S = Q K^top / sqrt(d)$\ 将 $N^2$ 个分数元素写回片外显存],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.30, 2.36), (6.50, 3.48),
    tiny[*第二步（逐行归一化并写回显存）*\ 从显存读回整张 $S$ 求行极值与指数和\ 将 $N^2$ 个概率权重 $P$ 写回片外显存],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.30, 0.78), (6.50, 2.04),
    tiny[*第三步（读取概率矩阵并加权求和）*\ 再次读回 $N^2$ 规模的 $P$ 与 $V$ 相乘写 $O$\ 总访存达 $Theta(N d + N^2)$，受困于带宽与容量],
    bg: warn.lighten(91%), c: warn, w: 0.75pt)

  line((3.40, 5.25), (3.40, 4.92), stroke: 0.75pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  line((3.40, 3.80), (3.40, 3.48), stroke: 0.75pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  line((3.40, 2.36), (3.40, 2.04), stroke: 0.75pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))

  // 右栏 FlashAttention 片上分块在线重缩放（框宽 6.20 cm，每行 <= 20 汉字）
  let dx = 7.30
  rect((dx, 0.55), (W, 7.05), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((dx + 3.40, 6.70), anchor: "center", text(fill: accent)[*FlashAttention（片上流式在线重缩放）*])

  unit(draw, (dx + 0.30, 5.25), (dx + 6.50, 6.35),
    tiny[*片外高带宽显存（仅存 $O(N d)$ 张量）*\ 外层加载 $Q_i$（$B_r times d$），零 $S, P$ 落地\ 内层流式读入键值块 $K_j, V_j$（$B_c times d$）],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (dx + 0.30, 2.36), (dx + 6.50, 4.92),
    tiny[*片上共享内存与寄存器内层循环*\ 1. 片上算局部块分数 $S_(i j) = Q_i K_j^top / sqrt(d)$\ 2. 更新行最大值 $m_"new" = max(m_"old", m_"tile")$\ 3. 历史重缩放因子 $alpha = e^(m_"old" - m_"new")$\ 4. 更新指数和 $ell_"new" = alpha ell_"old" + sum e^(s - m_"new")$\ 5. 重缩放输出 $O_"new" = alpha O_"old" + P_(i j) V_j$],
    new: true, w: 0.85pt)

  unit(draw, (dx + 0.30, 0.78), (dx + 6.50, 2.04),
    tiny[*循环尾声一次性归一化写回*\ 扫完键值块后算 $O_i = O_"last" / ell_"last"$ 写回一次\ 总访存降至 $Theta(N^2 d^2 / M)$，$M$ 为片上容量],
    bg: white, c: accent, w: 0.75pt)

  line((dx + 3.40, 5.25), (dx + 3.40, 4.92), stroke: 0.8pt + accent, mark: arrow(accent))
  line((dx + 3.40, 2.36), (dx + 3.40, 2.04), stroke: 0.8pt + accent, mark: arrow(accent))

  content((W / 2, 0.18), anchor: "center",
    small[借在线 Softmax 同步重缩放历史累加器，消除 $N times N$ 注意力中间矩阵的片外显存读写])
})
