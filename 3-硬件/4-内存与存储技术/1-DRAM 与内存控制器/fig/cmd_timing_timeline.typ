// ACT-RD-PRE 核心命令状态机与三类访存时序约束时间线。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上部：单存储体核心状态机
  rect((0, 4.6), (17.6, 7.2), radius: 0.16, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((8.8, 6.8), anchor: "center", text(fill: accent, weight: "bold")[单存储体同步命令状态机])

  unit(draw, (0.7, 5.0), (5.0, 6.25),
    small[预充电空闲态\ 位线均衡于 $V_("DD")/2$],
    bg: white, c: ink)

  unit(draw, (7.1, 5.0), (11.7, 6.25),
    small[行激活打开态\ 目标行驻留行缓冲],
    new: true)

  unit(draw, (13.6, 5.0), (17.0, 6.25),
    small[周期刷新态\ `REF` (占 $t_("RFC")$)],
    bg: bad.lighten(92%), c: bad)

  line((5.0, 5.88), (7.1, 5.88), stroke: 0.85pt + accent, mark: arrow(accent))
  content((6.05, 6.16), anchor: "center", tiny[`ACT` ($t_("RCD")$)])
  line((7.1, 5.32), (5.0, 5.32), stroke: 0.85pt + bad, mark: arrow(bad))
  content((6.05, 5.02), anchor: "center", tiny[满 $t_("RAS")$ 发 `PRE` ($t_("RP")$)])

  line((11.7, 5.62), (12.85, 5.62), stroke: 0.85pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.65))
  content((12.3, 6.08), anchor: "center", tiny[`RD`/`WR` ($t_("CL")$)])

  line((5.0, 5.0), (13.6, 5.0), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))

  // 下部：三类访存延迟时间线
  rect((0, 0.2), (17.6, 4.3), radius: 0.16, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((8.8, 3.92), anchor: "center", text(weight: "bold")[三类访存延迟阶梯（请求就绪至首笔数据输出）])

  // 1. 行命中
  content((1.6, 3.18), anchor: "center", small(text(fill: okcol, weight: "bold")[行命中]))
  unit(draw, (3.1, 2.84), (4.4, 3.52), small[`RD`], bg: okcol.lighten(88%), c: okcol)
  line((4.4, 3.18), (6.8, 3.18), stroke: 0.9pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.65))
  content((5.6, 3.46), anchor: "center", tiny[$t_("CL") approx$ 14 ns])
  unit(draw, (6.8, 2.84), (9.2, 3.52), small[数据突发], bg: okcol.lighten(84%), c: okcol)
  content((13.3, 3.18), anchor: "center", small[已驻留行缓冲，约 14 ns])

  // 2. 行关闭
  content((1.6, 2.05), anchor: "center", small(text(fill: accent, weight: "bold")[行关闭]))
  unit(draw, (3.1, 1.71), (4.4, 2.39), small[`ACT`], new: true)
  line((4.4, 2.05), (6.7, 2.05), stroke: 0.9pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  content((5.55, 2.33), anchor: "center", tiny[$t_("RCD")$])
  unit(draw, (6.7, 1.71), (8.0, 2.39), small[`RD`], new: true)
  line((8.0, 2.05), (10.3, 2.05), stroke: 0.9pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  content((9.15, 2.33), anchor: "center", tiny[$t_("CL")$])
  unit(draw, (10.3, 1.71), (12.7, 2.39), small[数据突发], new: true)
  content((15.15, 2.05), anchor: "center", small[$t_("RCD")+t_("CL") approx$ 28 ns])

  // 3. 行冲突
  content((1.6, 0.92), anchor: "center", small(text(fill: bad, weight: "bold")[行冲突]))
  unit(draw, (3.1, 0.58), (4.4, 1.26), small[`PRE`], bg: bad.lighten(90%), c: bad)
  line((4.4, 0.92), (6.5, 0.92), stroke: 0.9pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.65))
  content((5.45, 1.20), anchor: "center", tiny[$t_("RP")$])
  unit(draw, (6.5, 0.58), (7.8, 1.26), small[`ACT`], bg: bad.lighten(90%), c: bad)
  line((7.8, 0.92), (9.9, 0.92), stroke: 0.9pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.65))
  content((8.85, 1.20), anchor: "center", tiny[$t_("RCD")$])
  unit(draw, (9.9, 0.58), (11.2, 1.26), small[`RD`], bg: bad.lighten(90%), c: bad)
  line((11.2, 0.92), (13.3, 0.92), stroke: 0.9pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.65))
  content((12.25, 1.20), anchor: "center", tiny[$t_("CL")$])
  unit(draw, (13.3, 0.58), (15.5, 1.26), small[数据突发], bg: bad.lighten(84%), c: bad)
  content((16.55, 0.92), anchor: "center", tiny[$gt.eq$ 42 ns])
})
