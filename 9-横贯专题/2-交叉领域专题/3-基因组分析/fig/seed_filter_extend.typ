// 9.2.3 图 3 现代读段映射器的种子-过滤-扩展三阶段流水线与数量级复杂度削减。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.02
  let bw = 4.06
  let gap = 0.92

  unit(draw, (0, 5.26), (W, 6.44),
    align(center)[*直接匹配的算力困境* #small[（精确匹配会漏掉真实变异与测序误码；单条 `150 bp` 读段若对 `3.2 Gbp` 全序列填表需 $4.8 times 10^11$ 单元，数亿条读段在通用多核主机上需数十年 CPU 时间）]],
    bg: grey.lighten(35%), c: ink, w: 0.8pt)

  // 阶段一 种子定位
  unit(draw, (0, 1.62), (bw, 4.86),
    align(center)[#small(text(fill: accent)[*阶段一 离线索引与种子定位*])\ #tiny[*Seeding（微秒级查表）*]\ #v(3pt)
      #tiny[构造 `(w, k)`-Minimizer 哈希表\ 或 BWT 加 FM-Index（仅 `2-4 GiB`）\
        在 $O(|s|)$ 步内定位短种子精确命中\
        #text(fill: warn)[高频重复区产生大量假阳性候选]]],
    new: true, w: 0.9pt)

  line((bw + 0.06, 3.24), (bw + gap - 0.06, 3.24), stroke: 0.9pt + accent, mark: arrow(accent))
  content((bw + gap / 2, 3.74), anchor: "center", align(center, tiny[海量\ 候选流]))

  // 阶段二 零漏报预比对过滤
  let x2 = bw + gap
  unit(draw, (x2, 1.62), (x2 + bw, 4.86),
    align(center)[#small(text(fill: gold.darken(15%))[*阶段二 无错杀预比对过滤*])\ #tiny[*Pre-Alignment Filtering*]\ #v(3pt)
      #tiny[鸽巢原理将允许 $e$ 次错误的读段\ 均分为 $e + 1$ 段互不重叠子串\ 真实匹配必含至少 1 段零错误命中\
        #text(fill: safe)[*严守零假阴性，筛除逾 95% 假候选*]]],
    bg: gold.lighten(91%), c: gold.darken(10%), w: 0.9pt)

  line((x2 + bw + 0.06, 3.24), (x2 + bw + gap - 0.06, 3.24), stroke: 0.9pt + gold.darken(10%), mark: arrow(gold.darken(10%)))
  content((x2 + bw + gap / 2, 3.74), anchor: "center", align(center, tiny[少量高\ 潜候选]))

  // 阶段三 带状仿射动态规划扩展
  let x3 = 2 * (bw + gap)
  unit(draw, (x3, 1.62), (x3 + bw, 4.86),
    align(center)[#small(text(fill: safe)[*阶段三 序列比对与带状扩展*])\ #tiny[*Alignment / Extension*]\ #v(3pt)
      #tiny[运行 Gotoh 三状态（$M, I, D$）仿射\ 空位动态规划（高开启 $o$、低延续 $e_"ext"$）\
        仅在主对角线带宽 $2 w + 1$ 内填表\
        #text(fill: safe)[单次检验由 $O(m^2)$ 压至 $O(w m)$]]],
    bg: safe.lighten(91%), c: safe, w: 0.9pt)

  unit(draw, (0, 0.10), (W, 1.28),
    align(center)[*跨层性能特征（呼应 9.2.1 阿姆达尔剖析）* #small[（未加预过滤时逾半算力浪掷于注定失败的动态规划；阶段二依赖高带宽轻量扫描，阶段三具备规则反斜线波前并行性，共同构成 9.2.4 软硬件协同靶点）]],
    bg: accent.lighten(93%), c: accent, w: 0.8pt)
})
