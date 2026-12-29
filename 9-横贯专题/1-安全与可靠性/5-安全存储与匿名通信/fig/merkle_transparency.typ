// 默克尔哈希树域分离包含性证明与只读追加透明日志一致性证明
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.10 cm
  // 左栏 0..8.15 (域分离构造与校验 B2 的 O(log N) 包含性证明)
  rect((0, 0), (8.15, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((4.07, 5.88), anchor: "center", [*默克尔树域分离与包含性证明（校验块 $B_2$）*])

  // 树根 R4 (客户端本地可信保存 32 B)
  unit(draw, (2.35, 4.70), (5.80, 5.50),
    [*本地可信根 $R_4$* #tiny[(32 B)]\ #tiny[$H("0x01" || h_(01) || h_(23))$]],
    bg: accent.lighten(86%), c: accent, w: 0.9pt)

  // 中间内部节点 h01 (作为兄弟证明节点提供) 与 h23 (客户端自底向上重算)
  unit(draw, (0.45, 3.15), (3.75, 4.00),
    [*证明节点 $h_(01)$*\ #tiny[服务器附带兄弟哈希 2]],
    bg: gold.lighten(86%), c: gold, w: 0.85pt)
  unit(draw, (4.40, 3.15), (7.70, 4.00),
    [*重算节点 $h_(23)$*\ #tiny[$H("0x01" || h_2 || h_3)$]],
    bg: accent.lighten(92%), c: accent, w: 0.85pt)

  line((2.10, 4.00), (3.50, 4.70), stroke: 0.8pt + gold, mark: arrow(gold))
  line((6.05, 4.00), (4.65, 4.70), stroke: 0.85pt + accent, mark: arrow(accent))

  // 四个叶哈希节点 h0, h1, h2, h3
  let lx = (0.25, 2.20, 4.25, 6.20)
  let lw = 1.70
  unit(draw, (lx.at(0), 1.75), (lx.at(0) + lw, 2.50),
    tiny[叶 $h_0$\ $H("0x00"||B_0)$], bg: white, c: ink.lighten(35%))
  unit(draw, (lx.at(1), 1.75), (lx.at(1) + lw, 2.50),
    tiny[叶 $h_1$\ $H("0x00"||B_1)$], bg: white, c: ink.lighten(35%))
  unit(draw, (lx.at(2), 1.75), (lx.at(2) + lw, 2.50),
    tiny[*待验叶 $h_2$*\ $H("0x00"||B_2)$], bg: ok.lighten(86%), c: ok, w: 0.9pt)
  unit(draw, (lx.at(3), 1.75), (lx.at(3) + lw, 2.50),
    tiny[*证明叶 $h_3$*\ 兄弟哈希 1], bg: gold.lighten(86%), c: gold, w: 0.9pt)

  line((lx.at(0) + lw / 2, 2.50), (1.75, 3.15), stroke: 0.65pt + ink.lighten(45%))
  line((lx.at(1) + lw / 2, 2.50), (2.45, 3.15), stroke: 0.65pt + ink.lighten(45%))
  line((lx.at(2) + lw / 2, 2.50), (5.70, 3.15), stroke: 0.85pt + ok, mark: arrow(ok))
  line((lx.at(3) + lw / 2, 2.50), (6.40, 3.15), stroke: 0.8pt + gold, mark: arrow(gold))

  // 目标读取数据块 B2 与底部域分离说明
  unit(draw, (4.25, 0.86), (5.95, 1.42),
    tiny[*目标块 $B_2$*], bg: ok.lighten(90%), c: ok, w: 0.85pt)
  line((5.10, 1.42), (5.10, 1.75), stroke: 0.85pt + ok, mark: arrow(ok))

  unit(draw, (0.25, 0.12), (7.90, 0.72),
    tiny[叶前缀 `0x00` 与内部前缀 `0x01` 严格域分离\ 阻止把 64 B 内部节点拼接值伪装成叶数据块],
    bg: white, c: accent, w: 0.7pt)

  // 右栏 8.35..13.95 (只读追加透明日志一致性证明)
  rect((8.35, 0), (13.95, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((11.15, 5.88), anchor: "center", [*只读追加日志与一致性证明*])

  unit(draw, (9.20, 4.70), (13.10, 5.50),
    [*新树根 $R_6$* #tiny[(含 6 条记录)]\ #tiny[$H("0x01" || R_4 || h_(45))$]],
    bg: accent.lighten(86%), c: accent, w: 0.9pt)

  unit(draw, (8.58, 2.98), (11.02, 4.12),
    [*旧树根 $R_4$*\ #tiny[审计员已存快照\ 覆盖旧叶 $B_0..B_3$]],
    bg: ok.lighten(86%), c: ok, w: 0.85pt)
  unit(draw, (11.28, 2.98), (13.72, 4.12),
    [*增量根 $h_(45)$*\ #tiny[一致性证明节点\ 覆盖新叶 $B_4, B_5$]],
    bg: gold.lighten(86%), c: gold, w: 0.85pt)

  line((9.80, 4.12), (10.70, 4.70), stroke: 0.85pt + ok, mark: arrow(ok))
  line((12.50, 4.12), (11.60, 4.70), stroke: 0.8pt + gold, mark: arrow(gold))

  unit(draw, (11.28, 1.76), (12.42, 2.46),
    tiny[新叶 $B_4$], bg: white, c: ink.lighten(25%))
  unit(draw, (12.58, 1.76), (13.72, 2.46),
    tiny[新叶 $B_5$], bg: white, c: ink.lighten(25%))
  line((11.85, 2.46), (12.25, 2.98), stroke: 0.7pt + ink.lighten(30%))
  line((13.15, 2.46), (12.75, 2.98), stroke: 0.7pt + ink.lighten(30%))

  unit(draw, (8.58, 0.12), (13.72, 1.50),
    tiny[*防历史篡改闭环*\ 审计员仅凭旧根 $R_4$ 与 $O(log N)$ 个\ 子树哈希即可核验新树完整继承旧记录\ 任何暗中撤回或改写历史必当场露馅],
    bg: white, c: warn, w: 0.75pt)
})
