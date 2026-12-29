#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Switchable Power Domain
  rect((0, 0), (10.1, 7.3), radius: 0.15, fill: bad.lighten(95%),
    stroke: (paint: bad, thickness: 0.9pt, dash: "dashed"))
  content((5.05, 6.90), anchor: "center", text(fill: bad)[可关断电源域（CPU_BIG / NPU_NTC）])

  box_node(draw, (0.4, 5.15), (9.7, 6.45),
    small[高阈值 PMOS 头开关菊花链（VDD → VVDD）\
      #tiny[关断逾 95% 漏电；分段导通抑涌浪电流]],
    bg: white, c: bad)

  line((2.6, 5.15), (2.6, 4.55), stroke: 0.85pt + bad, mark: arrow(bad))
  line((7.3, 5.15), (7.3, 4.55), stroke: 0.85pt + bad, mark: arrow(bad))

  box_node(draw, (0.4, 2.05), (4.8, 4.52),
    small[普通逻辑主体\ #tiny[断电后状态清零\ 输出呈浮空高阻]],
    bg: white, c: ink)

  box_node(draw, (5.1, 2.05), (9.7, 4.52),
    small[保持触发器 RFF\ #tiny[细常开轨供气球锁存\ SAVE 锁存 / RESTORE 恢复]],
    bg: accent.lighten(90%), c: accent)

  box_node(draw, (0.4, 0.35), (9.7, 1.55),
    tiny[对称拓扑：在虚拟地与真实地间串联 HVT NMOS 尾开关管],
    bg: grey, c: ink.lighten(30%))

  // Boundary Isolation Cell
  box_node(draw, (10.6, 2.15), (13.7, 4.45),
    small[隔离单元 ISO\ #tiny[常开供电\ 断电前钳位 0/1\ 阻断直通电流]],
    bg: warm.lighten(88%), c: warm)

  line((9.7, 3.30), (10.6, 3.30), stroke: 0.9pt + bad, mark: arrow(bad))
  line((13.7, 3.30), (14.3, 3.30), stroke: 0.9pt + warm, mark: arrow(warm))

  // Always-On Management Domain
  rect((14.3, 0), (17.6, 7.3), radius: 0.15, fill: okcol.lighten(92%), stroke: 0.9pt + okcol)
  content((15.95, 6.90), anchor: "center", text(fill: okcol)[常开域 AON])

  box_node(draw, (14.6, 1.55), (17.3, 6.35),
    small[电源管理\ 控制器 PMC\ \ #tiny[按序驱动钳位、\ 保持与头开关]],
    bg: white, c: okcol)

  line((14.6, 4.95), (12.15, 4.95), (12.15, 4.45), stroke: 0.8pt + okcol, mark: arrow(okcol))
})
