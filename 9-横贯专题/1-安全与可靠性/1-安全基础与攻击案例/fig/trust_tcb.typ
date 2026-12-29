// 9.1.1 信任边界、可信计算基（TCB）收缩与经典设计原则对照图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 13.95 cm，左栏 6.40 cm，间距 1.15 cm，右栏 6.40 cm

  // 左侧外框
  rect((0, 0.08), (6.40, 6.00), radius: 0.12, fill: warn.lighten(96%), stroke: 0.9pt + warn)
  content((3.20, 5.66), anchor: "center", text(fill: warn)[*脆弱单体架构（庞大 TCB 与未仲裁旁路）*])

  // 外部对手与旁路说明（均位于 x = 0.22..2.12）
  unit(draw, (0.22, 3.85), (2.12, 5.15),
    align(center)[#small[*外部对手*]\ #tiny[畸形网络报文\ 探测内部端口]],
    bg: warn.lighten(86%), c: warn)

  unit(draw, (0.22, 1.85), (2.12, 3.15),
    align(center)[#tiny(text(fill: warn)[*未仲裁调试旁路*\ 默认放行管理口\ 绕过前置检查])],
    bg: white, c: warn, w: 0.75pt)

  // 庞大信任边界（x = 2.45..6.18）
  rect((2.45, 0.35), (6.18, 5.25), radius: 0.10, fill: white, stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"))
  content((4.31, 4.98), anchor: "center", tiny(text(fill: warn)[单体大进程全处于 TCB 内]))

  unit(draw, (2.60, 3.55), (6.04, 4.68),
    align(center)[#small[*复杂协议解析器*]\ #tiny[持最高特权，违背最小权限]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (2.60, 2.08), (6.04, 3.20),
    align(center)[#small[*核心业务与存储引擎*]\ #tiny[与解析器共享可写地址空间]],
    bg: grey, c: ink)

  unit(draw, (2.60, 0.58), (6.04, 1.72),
    align(center)[#small[*私钥与系统管理模块*]\ #tiny[解析器一处溢出即危及私钥]],
    bg: warn.lighten(88%), c: warn)

  line((2.12, 4.50), (2.60, 4.20), stroke: 0.85pt + warn, mark: arrow(warn))
  line((1.17, 3.85), (1.17, 3.15), stroke: (paint: warn, thickness: 0.9pt, dash: "densely-dotted"), mark: arrow(warn))
  line((1.17, 1.85), (1.17, 1.15), (2.60, 1.15), stroke: (paint: warn, thickness: 0.9pt, dash: "densely-dotted"), mark: arrow(warn))

  // 中间转换箭头
  line((6.52, 3.04), (7.43, 3.04), stroke: 1.1pt + accent, mark: arrow(accent))
  content((6.98, 3.60), anchor: "center", align(center, tiny(text(fill: accent)[*收缩 TCB*\ *分层隔离*])))

  // 右侧外框
  rect((7.55, 0.08), (13.95, 6.00), radius: 0.12, fill: accent.lighten(96%), stroke: 0.9pt + accent)
  content((10.75, 5.66), anchor: "center", text(fill: accent)[*安全设计架构（最小 TCB 与完全仲裁）*])

  // 外部输入与受限沙箱（处于 TCB 之外，x = 7.77..9.67）
  unit(draw, (7.77, 3.85), (9.67, 5.15),
    align(center)[#small[*不可信输入*]\ #tiny[收敛全部入口\ 消除隐蔽旁路]],
    bg: grey, c: ink)

  unit(draw, (7.77, 1.75), (9.67, 3.35),
    align(center)[#small[*受限解析沙箱*]\ #tiny[移出 TCB 之外\ 仅持解析权限\ 崩溃不损私钥]],
    bg: white, c: ink)

  line((8.72, 3.85), (8.72, 3.35), stroke: 0.85pt + ink, mark: arrow(ink))
  content((8.72, 1.00), anchor: "center", align(center, tiny(text(fill: accent)[攻击面大幅收敛\ 单点失陷可控])))

  // 收缩后的最小 TCB（x = 10.02..13.73）
  rect((10.00, 0.35), (13.75, 5.25), radius: 0.10, fill: white, stroke: (paint: ok, thickness: 1.1pt, dash: "dashed"))
  content((11.88, 4.98), anchor: "center", tiny(text(fill: ok)[*最小可信计算基 TCB（短小可审计）*]))

  unit(draw, (10.16, 3.45), (13.60, 4.68),
    align(center)[#small[*参考监视器（完全仲裁）*]\ #tiny[逐次核验、默认拒绝、机制精简]],
    bg: ok.lighten(90%), c: ok, w: 0.9pt)

  unit(draw, (10.16, 2.02), (13.60, 3.16),
    align(center)[#small[*特权分离与联合授权*]\ #tiny[高危指令须双独立凭证复核]],
    new: true)

  unit(draw, (10.16, 0.58), (13.60, 1.72),
    align(center)[#small[*隔离密钥核与审计*]\ #tiny[最小共享机制，仅暴露窄接口]],
    bg: ok.lighten(90%), c: ok)

  line((9.67, 4.45), (10.16, 4.20), stroke: 0.85pt + ok, mark: arrow(ok))
  line((9.67, 2.55), (9.86, 2.55), (9.86, 3.85), (10.16, 3.85), stroke: 0.85pt + ok, mark: arrow(ok))
  line((11.88, 3.45), (11.88, 3.16), stroke: 0.85pt + ok, mark: arrow(ok))
  line((11.88, 2.02), (11.88, 1.72), stroke: 0.85pt + ok, mark: arrow(ok))
})
