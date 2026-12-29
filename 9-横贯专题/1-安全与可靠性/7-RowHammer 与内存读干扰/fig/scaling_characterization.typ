// 9.1.7 多代 DRAM 临界翻转阈值微缩趋势与空间分布、真反相单元及数据图案特性图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 左侧面板 0 .. 6.75, 高 6.80
  rect((0, 0), (6.75, 6.80), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((3.37, 6.46), anchor: "center", [*工艺微缩下临界阈值 $N_"RH"$ 与激活余量*])
  content((3.37, 6.02), anchor: "center", tiny[对数横向比例（单窗口最大激活容量对比最小翻转阈值）])

  let bars = (
    (5.02, 6.00, ok, ok.lighten(88%), [64 ms 窗口最大激活], [约 $1.39 times 10^6$ 次（基准上限）]),
    (3.92, 4.10, accent, accent.lighten(88%), [早期新 DDR3 芯片], [$N_"RH" approx 139,000$ 次（近 10 倍余量）]),
    (2.82, 2.96, gold, gold.lighten(88%), [早期 DDR4 芯片], [$N_"RH" approx 35,000$ 次（约 40 倍余量）]),
    (1.72, 1.92, warn, warn.lighten(88%), [新近 DDR4 芯片], [$N_"RH" approx 10,000$ 次（超 130 倍余量）]),
    (0.62, 1.30, warn, warn.lighten(80%), [先进 LPDDR4/DDR5], [$N_"RH" approx 4,800$ 次（逾 270 倍余量）]),
  )

  for (yc, blen, col, bgc, lbl, valtxt) in bars {
    content((0.35, yc + 0.36), anchor: "west", tiny[*#lbl* #h(3pt) #text(fill: col)[#valtxt]])
    rect((0.35, yc - 0.16), (6.40, yc + 0.14), radius: 0.05, fill: white, stroke: 0.5pt + grey.darken(20%))
    rect((0.35, yc - 0.16), (0.35 + blen, yc + 0.14), radius: 0.05, fill: bgc, stroke: 0.8pt + col)
  }

  // 右侧面板 7.15 .. 13.95, 高 6.80
  rect((7.15, 0), (W, 6.80), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((10.55, 6.46), anchor: "center", [*实测空间分布、单元极性与数据图案规律*])

  unit(draw, (7.43, 4.56), (13.67, 6.10),
    align(center)[#text(fill: accent)[*空间非均匀性与芯片内地址加扰*]\
      #tiny[逻辑行号常经芯片内部异或电路映射为真实物理行 \ 物理距离 $plus.minus 1$ 受损最重，$plus.minus 2$ 与 $plus.minus 3$ 亦有微弱波及 \ 同一芯片脆弱位集合在生命周期内高度稳定可重复]],
    new: true, w: 0.85pt)

  unit(draw, (7.43, 2.18), (13.67, 4.28),
    align(center)[#text(fill: warn)[*真单元（True-Cell）与反相单元（Anti-Cell）*]\
      #tiny[存储电容物理漏电恒为高电荷状态向低电荷流失 \ 真单元以高电荷编码 `1`，受扰漏电产生 `1 → 0` 翻转 \ 反相单元高电荷编码 `0`，受扰漏电产生 `0 → 1` 翻转 \ 攻击者可离线扫描模板，按目标位方向对齐物理页]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  unit(draw, (7.43, 0.24), (13.67, 1.90),
    align(center)[#text(fill: gold)[*行条纹图案、温度敏感度与刷新缩放*]\
      #tiny[攻击行写全 `1` 且受害行写全 `0` 的条纹加速电荷泄漏 \ 读干扰呈现独特温度敏感窗口，有别于常规热漏电 \ 缩短刷新周期可抬升容忍度，却付出显著带宽代价]],
    bg: gold.lighten(90%), c: gold, w: 0.85pt)
})
