// 9.2.4 Myers 64 位列差分位向量并行与一维反斜线波前线性脉动阵列架构对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10
  let lw = 6.80
  let rx = 7.30

  // 左半幅 Myers 位向量算法
  unit(draw, (0, 5.06), (lw, 5.92),
    align(center)[*通用处理器侧 Myers 列垂直差分位向量并行*\
      #tiny[利用相邻单元格差值性质在单个 64 位机器字内一次更新整列]],
    bg: accent.lighten(90%), c: accent, w: 0.85pt)

  unit(draw, (0, 3.40), (lw, 4.82),
    align(center)[*数学不变量 相邻行编辑距离差仅取三值*\
      #tiny[$Delta v_(i, j) = D[i, j] - D[i - 1, j] in {-1, 0, +1}$\
      无需 32 位整数存绝对值，仅用两个 64 位寄存器\
      `VP`（记 $+1$）与 `VN`（记 $-1$）无损编码整列 64 行]],
    bg: white, c: accent)

  line((lw / 2, 3.40), (lw / 2, 3.10), stroke: 0.80pt + accent, mark: arrow(accent))

  unit(draw, (0, 1.56), (lw, 3.10),
    align(center)[*单参考字符推进一列（约 12 条位逻辑与加减指令）*\
      #tiny[查表取相等掩码 `EQ = PEQ[ch]`，借整数加法进位传播\
      一次算出 64 行水平差分 `PH`、`MH` 并移位更新 `VP`、`VN`\
      达成 $w = 64$ 倍字长并行，波前算法 WFA 按 $O(s dot e)$ 扩展]],
    new: true)

  // 右半幅 反斜线脉动阵列与 GenASM
  unit(draw, (rx, 5.06), (W, 5.92),
    align(center)[*专用硬件侧 一维反斜线波前线性脉动阵列*\
      #tiny[衔接 3.6.4 脉动思想，反对角线无依赖单元格映射为直连 PE 链]],
    bg: safe.lighten(90%), c: safe, w: 0.85pt)

  unit(draw, (rx, 3.64), (W, 4.82),
    align(center)[*反对角线并行性 同一 $i + j = k$ 斜线彼此零依赖*\
      #tiny[单元格 $(i, j)$ 仅依赖左上、正上与正左三个紧邻前驱\
      同一反对角线所有格子可由一排处理单元在同一拍内同步算出]],
    bg: white, c: safe)

  // 绘制 4 个串联 PE 示意
  let pe_w = 1.38
  let pe_gap = 0.42
  for k in range(4) {
    let px = rx + k * (pe_w + pe_gap)
    unit(draw, (px, 2.50), (px + pe_w, 3.38),
      align(center)[#tiny[*PE #k*\ 算第 #k 行\ 邻间直传]],
      bg: safe.lighten(92%), c: safe)
    if k < 3 {
      line((px + pe_w, 2.94), (px + pe_w + pe_gap, 2.94), stroke: 0.80pt + safe, mark: arrow(safe))
    }
  }

  unit(draw, (rx, 1.56), (W, 2.26),
    align(center)[#tiny[*全流水每拍推进一列波前*（总计 $m + n - 1$ 周期，免除共享主存争用）]],
    bg: gold.lighten(91%), c: gold)

  // 底部 GenASM 与硬件优势收束栏
  unit(draw, (0, 0.08), (W, 1.32),
    align(center)[*专用近似匹配加速器 GenASM 的进一步精简（扩展 Shift-And 位自动机与位掩码回溯）*\
      #tiny[将动态规划转化为纯按位布尔移位自动机以消除算术进位链延迟，并用紧凑状态位掩码分块回溯取代大容量高功耗回溯 SRAM 访存，实现较通用多核 CPU 数十倍的每瓦吞吐提升]],
    bg: purple.lighten(93%), c: purple, w: 0.80pt)
})
