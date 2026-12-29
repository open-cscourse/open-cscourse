// 9.2.4 平移汉明距离（SHD）与硬件友好零假阴性位并行预比对过滤器机理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  unit(draw, (0, 5.06), (W, 5.94),
    align(center)[*零假阴性硬件友好预比对过滤流水线（以极低位运算代价拦截逾九成五错误候选）*\
      #tiny[在精确动态规划填表之前设立严格必要条件关卡，保证真实编辑距离不超过 $e$ 的读段候选 100% 放行]],
    bg: accent.lighten(92%), c: accent, w: 0.85pt)

  // 左栏输入候选对
  unit(draw, (0, 1.56), (3.10, 4.78),
    align(center)[*种子命中候选对*\ #v(3pt)
      #tiny[读段串 $R$（长 $m$）\ 参考切片 $T$（长 $n$）\ 允许最大编辑数 $e$\ #v(3pt)
      逾 `95%` 候选实为\ 假阳性高错误片段]],
    bg: grey.lighten(35%), c: ink)

  line((3.10, 3.17), (3.55, 3.17), stroke: 0.85pt + accent, mark: arrow(accent))

  // 中栏三步位级流水
  unit(draw, (3.55, 3.72), (10.55, 4.78),
    align(center)[*第一步 生成 $2e + 1$ 条平移异或失配掩码 $H_d$*\
      #tiny[将参考切片在 $[-e, +e]$ 内平移并与读段按位比较\ 匹配记 `0`、失配记 `1`，覆盖全部合法插入与缺失偏移]],
    new: true)

  line((7.05, 3.72), (7.05, 3.44), stroke: 0.80pt + accent, mark: arrow(accent))

  unit(draw, (3.55, 2.38), (10.55, 3.44),
    align(center)[*第二步 短零游程消除（SRS 位移掩码或 FPGA 查找表）*\
      #tiny[四字母随机串单碱基有 `25%` 概率巧合为 `0`\ 将 `101` 与 `1001` 孤立短零段翻转为 `1`，完整保留长匹配段]],
    bg: gold.lighten(90%), c: gold)

  line((7.05, 2.38), (7.05, 2.12), stroke: 0.80pt + accent, mark: arrow(accent))

  unit(draw, (3.55, 1.56), (10.55, 2.12),
    align(center)[#tiny[*第三步 跨条带按位与归约加 `POPCNT`*（核验 `1` 总数不超过零漏报阈值 $e(1 + s_max)$）]],
    new: true)

  // 右栏分流结果
  line((10.55, 3.60), (11.00, 3.95), stroke: 0.85pt + safe, mark: arrow(safe))
  unit(draw, (11.00, 3.28), (W, 4.78),
    align(center)[#text(fill: safe)[*极少数幸存候选*]\ #v(2pt)
      #tiny[仅占总数 `1%` 至 `5%`\ 送入精确动态规划验证\ *假阴性率严格为 0%*]],
    bg: safe.lighten(91%), c: safe)

  line((10.55, 2.55), (11.00, 2.25), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (11.00, 1.56), (W, 3.04),
    align(center)[#text(fill: warn)[*海量假阳性淘汰*]\ #v(2pt)
      #tiny[`95%` 至 `99%` 候选\ 数纳秒纯位运算内丢弃\ 免除昂贵 $O(m^2)$ 填表]],
    bg: warn.lighten(91%), c: warn)

  // 底部演进对比横栏
  unit(draw, (0, 0.08), (W, 1.32),
    align(center)[*预比对过滤硬件协同演进谱系*\
      #tiny[SHD 利用 CPU SIMD 向量移位与位统计吞吐处理短读段，GateKeeper 与 Shouji 利用 FPGA 查找表并行扫描邻域窗口，SneakySnake 将高噪声长读段近似匹配转化为芯片布线单源单汇最少障碍迷宫路由]],
    bg: purple.lighten(93%), c: purple, w: 0.80pt)
})
