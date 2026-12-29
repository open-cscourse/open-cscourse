// 9.1.7 DRAM 1T1C 子阵列双侧夹击字线耦合漏电与翻转页表项 PFN 自映射提权原理图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.15

  // 左侧面板 0 .. 6.85, 高 7.45
  rect((0, 0), (6.85, 7.45), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((3.42, 7.12), anchor: "center", [*DRAM 子阵列双侧夹击与电荷加速泄漏*])

  for bx in (1.35, 3.42, 5.50) {
    line((bx, 6.55), (bx, 1.25), stroke: (paint: ink.lighten(35%), thickness: 0.7pt, dash: "dashed"))
  }

  unit(draw, (0.30, 5.52), (6.55, 6.66),
    align(center)[*上攻击行 $R - 1$（用户合法拥有）*\
      #tiny[字线 `WL(R-1)` 高频反复 `ACT` 开启与 `PRE` 关闭]],
    bg: warn.lighten(88%), c: warn, w: 0.9pt)

  for ax in (1.55, 5.30) {
    line((ax, 5.50), (ax, 4.94), stroke: 0.9pt + warn, mark: arrow(warn))
  }
  content((3.42, 5.22), anchor: "center", box(fill: white, inset: 2pt, tiny(text(fill: warn)[电磁耦合与桥接漏电])))

  unit(draw, (0.30, 3.42), (6.55, 4.90),
    align(center)[*紧邻受害行 $R$（无权限内核页表物理行）*\
      #tiny[双侧字线压差与载流子注入使电容 $C_v$ 加速失荷 \ 在 $t_"REFW"$ 刷新到来前跌穿判决阈值 $V_"th"$ 发生位翻转]],
    bg: gold.lighten(86%), c: gold, w: 1.0pt)

  for ax in (1.55, 5.30) {
    line((ax, 2.86), (ax, 3.40), stroke: 0.9pt + warn, mark: arrow(warn))
  }
  content((3.42, 3.13), anchor: "center", box(fill: white, inset: 2pt, tiny(text(fill: warn)[衬底注入叠加双侧夹击])))

  unit(draw, (0.30, 1.70), (6.55, 2.84),
    align(center)[*下攻击行 $R + 1$（同一存储体用户行）*\
      #tiny[与 $R - 1$ 交替激活，迫使行缓冲器不断写回重开]],
    bg: warn.lighten(88%), c: warn, w: 0.9pt)

  unit(draw, (0.30, 0.24), (6.55, 1.30),
    align(center)[*存储体行缓冲器（读出放大器阵列）*\
      #tiny[同存储体不同行冲突迫使每次访存均触发真实字线开关]],
    new: true, w: 0.85pt)

  line((6.90, 4.16), (7.25, 4.16), stroke: 1.1pt + warn, mark: arrow(warn))

  // 右侧面板 7.30 .. 14.15, 高 7.45 (每个 3 行框高 1.36 cm)
  rect((7.30, 0), (W, 7.45), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((10.72, 7.12), anchor: "center", [*绕过缓存与页表项自映射提权闭环*])

  let steps = (
    (5.36, 6.72, accent, accent.lighten(90%),
      [*1. 绕过处理器各级缓存*],
      [执行 `clflush` 指令或构造组相联冲突驱逐集 \ 使重复读直达内存控制器并命中同体双攻击行]),
    (3.66, 5.02, accent, accent.lighten(90%),
      [*2. 页表项喷射（PTE Spray）布阵*],
      [映射海量虚拟内存区域诱导内核分配数千张页表 \ 高概率令某张内核页表恰好落入脆弱受害行 $R$]),
    (1.96, 3.32, warn, warn.lighten(88%),
      [*3. 敲翻页表项物理页框号（PFN）*],
      [双侧敲击翻转受害页表项 `PTE` 中的 `PFN` 比特 \ 使用户虚拟页 `V_u` 从普通数据页改指某张页表自身]),
    (0.24, 1.62, gold, gold.lighten(88%),
      [*4. 用户态自映射读写夺取最高特权*],
      [无特权进程直接向虚拟页 `V_u` 写入伪造页表项 \ 即可映射并篡改任意内核代码或凭据物理页]),
  )

  for (yb, yt, col, bgc, ttl, dsc) in steps {
    unit(draw, (7.58, yb), (13.87, yt),
      align(center)[#text(fill: col)[#ttl] \ #tiny(dsc)],
      bg: bgc, c: col, w: 0.85pt)
  }

  line((10.72, 5.36), (10.72, 5.04), stroke: 0.85pt + ink, mark: arrow(ink))
  line((10.72, 3.66), (10.72, 3.34), stroke: 0.85pt + warn, mark: arrow(warn))
  line((10.72, 1.96), (10.72, 1.64), stroke: 0.85pt + gold, mark: arrow(gold))
})
