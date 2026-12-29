#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.4), (5.2, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((2.6, 5.75), anchor: "center", bold[片上 MBIST 控制器])

  boxnode(draw, (0.35, 3.35), (4.85, 5.15),
    [#bold[行进测试状态机]\ #small[March C- 序列 (10N)\ 升降序全速交替读写]],
    bg: white, c: accent)

  boxnode(draw, (0.35, 0.85), (4.85, 2.85),
    [#bold[响应比较与诊断]\ #small[对比期望读出数据\ 记录粘连与耦合坏位]],
    bg: accent.lighten(91%), c: accent)

  line((5.2, 4.25), (5.8, 4.25), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.8, 1.85), (5.2, 1.85), stroke: 0.85pt + bad, mark: arrow(bad))

  rect((5.8, 0.4), (11.4, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((8.6, 5.75), anchor: "center", bold[SRAM 阵列与冗余行列])

  for r in range(4) {
    for c in range(4) {
      let x0 = 6.25 + c * 0.82
      let y0 = 2.15 + r * 0.72
      let is_bad = (r == 3 and c == 2)
      rect((x0, y0), (x0 + 0.72, y0 + 0.60),
        radius: 0.05,
        fill: if is_bad { bad.lighten(82%) } else { white },
        stroke: 0.65pt + (if is_bad { bad } else { ink.lighten(30%) }))
      if is_bad {
        content((x0 + 0.36, y0 + 0.30), anchor: "center", tiny(text(fill: bad)[坏位]))
      }
    }
  }

  boxnode(draw, (9.75, 2.15), (11.05, 4.91),
    [#small(text(fill: okcol)[冗\ 余\ 列])],
    bg: okcol.lighten(88%), c: okcol)

  boxnode(draw, (6.25, 0.85), (9.43, 1.80),
    [#small(text(fill: okcol)[备用冗余行])],
    bg: okcol.lighten(88%), c: okcol)

  line((8.25, 4.91), (8.25, 5.26), (10.40, 5.26), (10.40, 4.91),
    stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(okcol))

  line((11.4, 3.30), (12.0, 3.30), stroke: 0.85pt + okcol, mark: arrow(okcol))

  rect((12.0, 0.4), (17.2, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((14.6, 5.75), anchor: "center", bold[电子熔丝 eFuse 修复])

  boxnode(draw, (12.35, 3.35), (16.85, 5.15),
    [#bold[探针台熔丝烧写]\ #small[非易失固化失效行列\ 物理坐标映射表]],
    bg: warm.lighten(92%), c: warm)

  boxnode(draw, (12.35, 0.85), (16.85, 2.85),
    [#bold[上电译码自愈旁路]\ #small[硬件透明替换坏行坏列\ 挽救大容量存储良率]],
    bg: okcol.lighten(90%), c: okcol)
})
