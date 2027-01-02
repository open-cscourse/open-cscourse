// 图 4：分支误预测冲刷代价与两位饱和计数器状态机。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半部：EX 级误预测 2 周期冲刷示意
  rect((0.0, 0.65), (5.55, 5.10), radius: 0.12, fill: warn.lighten(96%), stroke: 0.85pt + warn)
  content((2.78, 4.78), anchor: "center", small(text(fill: warn)[*EX 级误预测冲刷（2 气泡）*]))

  unit(draw, (0.35, 3.65), (5.20, 4.38), tiny[`BEQ` 在 EX 级发现预测错误], bg: white, c: ink)
  unit(draw, (0.35, 2.65), (5.20, 3.35), tiny[清空 `ID/EX` 与 `IF/ID` 两条错路指令], bg: warn.lighten(88%), c: warn)
  unit(draw, (0.35, 1.65), (5.20, 2.35), tiny[重定向 `PC` 至目标地址并重取], bg: accent.lighten(90%), c: accent)
  line((2.78, 3.65), (2.78, 3.35), stroke: 0.8pt + warn, mark: arrow(warn))
  line((2.78, 2.65), (2.78, 2.35), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.78, 1.12), anchor: "center", tiny[静态不跳：每次跳转浪费 2 周期])

  // 右半部：两位饱和计数器状态机
  rect((5.95, 0.65), (14.40, 5.10), radius: 0.12, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((10.18, 4.78), anchor: "center", small(text(fill: accent)[*两位饱和计数器（2-Bit Counter）*]))

  let states = (
    (6.25, "00", "强不跳", white, ink),
    (8.30, "01", "弱不跳", grey.lighten(25%), ink),
    (10.35, "10", "弱跳转", accent.lighten(88%), accent),
    (12.40, "11", "强跳转", ok.lighten(84%), ok),
  )
  for (sx, code, name, bgc, sc) in states {
    unit(draw, (sx, 2.35), (sx + 1.65, 3.55), [*#code*\ #tiny[#name]], bg: bgc, c: sc, w: 0.85pt)
  }

  // 向右（实际跳转 T）
  for sx in (7.90, 9.95, 12.00) {
    line((sx, 3.25), (sx + 0.40, 3.25), stroke: 0.85pt + ok, mark: arrow(ok))
  }
  content((10.18, 3.92), anchor: "center", tiny(text(fill: ok)[跳转 Taken：计数加 1（上限 11）]))

  // 向左（实际不跳 NT）
  for sx in (8.30, 10.35, 12.40) {
    line((sx, 2.65), (sx - 0.40, 2.65), stroke: 0.85pt + warn, mark: arrow(warn))
  }
  content((10.18, 1.95), anchor: "center", tiny(text(fill: warn)[不跳 Not Taken：计数减 1（下限 00）]))

  // 滞回特性标注
  content((10.18, 1.15), anchor: "center",
    tiny[初始 01；热分支在 11 遇偶发不跳退至 10，下轮仍判跳])

  content((7.20, 0.20), anchor: "center",
    small[配合 BTB，两位预测器将分支过滤负载的误预测从 61 次降至 8 次])
})
