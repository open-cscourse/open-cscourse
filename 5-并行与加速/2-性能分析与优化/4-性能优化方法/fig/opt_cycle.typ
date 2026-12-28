// 5.2.4 科学性能优化五步闭环、瓶颈迁移与复杂度收益停止边界图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 左半部 五步科学性能优化闭环 (0 .. 7.55)
  rect((0, 0.10), (7.55, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(55%))
  content((3.775, 5.90), anchor: "center", [*科学性能优化五步闭环*])

  unit(draw, (0.35, 4.72), (7.20, 5.56),
    align(center)[*1. 确立服务等级目标与正确性基线*\
      #tiny[量化延迟与吞吐目标，固化黄金参考输出与误差容限测试]],
    bg: accent.lighten(90%), c: accent, w: 0.85pt)

  line((3.775, 4.72), (3.775, 4.32), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.35, 3.48), (7.20, 4.32),
    align(center)[*2. 稳态可复现测量与第一瓶颈剖析*\
      #tiny[预热后采集中位数，借火焰图、微结构槽位或时间线定位热点]],
    bg: white, c: accent, w: 0.85pt)

  line((3.775, 3.48), (3.775, 3.08), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.35, 2.24), (7.20, 3.08),
    align(center)[*3. 提出可证伪假设并核算定律上界*\
      #tiny[用阿姆达尔定律与屋顶线估算理论收益上限，淘汰无效改动]],
    bg: white, c: accent, w: 0.85pt)

  line((3.775, 2.24), (3.775, 1.84), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.35, 1.00), (7.20, 1.84),
    align(center)[*4. 单变量受控变更与输出等价门禁*\
      #tiny[每次仅引入一项机制改造，自动校验数值等价与回归套件]],
    bg: gold.lighten(90%), c: gold, w: 0.85pt)

  line((3.775, 1.00), (3.775, 0.58), stroke: 0.85pt + gold, mark: arrow(gold))

  unit(draw, (0.95, 0.18), (6.60, 0.58),
    align(center)[#tiny[*5. 复测核查瓶颈迁移，判定继续迭代或达标停止*]],
    bg: okcol.lighten(88%), c: okcol, w: 0.85pt)

  // 左侧回环箭头 (5 -> 2)
  line((0.95, 0.38), (0.16, 0.38), (0.16, 3.90), (0.35, 3.90),
    stroke: (paint: okcol, thickness: 0.85pt, dash: "dashed"), mark: arrow(okcol))

  // 右上半部 瓶颈接力迁移示意 (7.85 .. 14.10, 3.35 .. 6.20)
  rect((7.85, 3.35), (W, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(55%))
  content((10.975, 5.90), anchor: "center", [*主导瓶颈接力迁移*])

  // 三轮耗时条形图
  let bars = (
    (5.12, [初态], ((2.35, warn.lighten(35%), [热点甲 65%]), (1.35, gold.lighten(45%), [乙]), (0.55, accent.lighten(45%), [丙]))),
    (4.32, [一轮], ((0.45, warn.lighten(35%), [甲]), (1.35, gold.lighten(45%), [瓶颈乙 57%]), (0.55, accent.lighten(45%), [丙]))),
    (3.52, [二轮], ((0.45, warn.lighten(35%), [甲]), (0.32, gold.lighten(45%), [乙]), (0.55, accent.lighten(45%), [达标]))),
  )
  for (y, lbl, segs) in bars {
    content((8.38, y + 0.22), anchor: "center", tiny[*#lbl*])
    let cur = 8.80
    for (w_seg, col, txt) in segs {
      rect((cur, y), (cur + w_seg, y + 0.44), fill: col, stroke: 0.6pt + ink)
      content((cur + w_seg / 2, y + 0.22), anchor: "center", micro(txt))
      cur = cur + w_seg
    }
  }
  line((13.35, 3.45), (13.35, 5.62), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"))
  content((13.43, 4.55), anchor: "west", micro(text(fill: okcol)[目标\ 红线]))

  // 右下半部 复杂度与收益停止边界 (7.85 .. 14.10, 0.10 .. 3.16)
  rect((7.85, 0.10), (W, 3.16), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(55%))
  content((10.975, 2.88), anchor: "center", [*复杂度与收益递减停止边界*])

  // 坐标轴
  let ox = 8.55
  let oy = 0.56
  line((ox, oy), (13.75, oy), stroke: 0.75pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 2.60), stroke: 0.75pt + ink, mark: arrow(ink))
  content((11.15, 0.26), anchor: "center", micro[代码侵入度与维护代价])
  content((8.20, 1.56), anchor: "center", micro[有效\ 吞吐])

  // 屋顶线硬上界虚线
  line((ox, 2.34), (13.65, 2.34), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  content((12.45, 2.52), anchor: "center", micro(text(fill: warn)[屋顶线物理上限]))

  // 收益饱和曲线
  bezier((ox + 0.15, oy + 0.14), (10.90, 1.98), (9.20, 1.42), (10.10, 1.88), stroke: 1.15pt + accent)
  bezier((10.90, 1.98), (13.55, 2.20), (11.80, 2.10), (12.70, 2.17), stroke: 1.15pt + accent)

  // 最优停止点标记
  line((10.90, oy), (10.90, 2.34), stroke: (paint: okcol, thickness: 0.85pt, dash: "dotted"))
  circle((10.90, 1.98), radius: 0.08, fill: okcol, stroke: 0.7pt + white)
  content((10.80, 1.14), anchor: "east", align(right, micro(text(fill: okcol)[*高性价比区*\ 算法与缓存优化])))
  content((11.02, 1.14), anchor: "west", align(left, micro(text(fill: warn)[*过度优化区*\ 收益微弱且脆弱])))
})
