// 9.1.3 强制访问控制两大对偶多级安全格：Bell-LaPadula 保密格与 Biba 完整性格。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半部：Bell-LaPadula 保密格
  rect((0.0, 0.0), (8.3, 7.0), radius: 0.16, fill: blue_f.lighten(55%), stroke: 0.85pt + blue_s)
  content((4.15, 6.5), anchor: "center", text(fill: blue_s)[Bell-LaPadula 保密格（防机密外泄）])

  boxnode(draw, (2.0, 4.8), (6.3, 5.9), [绝密级 TopSecret], bg: white, c: blue_s)
  boxnode(draw, (2.0, 2.8), (6.3, 3.9), [机密级 Secret 主体], bg: blue_f, c: blue_s)
  boxnode(draw, (2.0, 0.8), (6.3, 1.9), [公开级 Public 客体], bg: white, c: blue_s)

  line((2.9, 1.9), (2.9, 2.8), stroke: 0.9pt + green_s, mark: arrow(green_s))
  content((1.9, 2.35), anchor: "east", small(text(fill: green_s)[许下读]))
  line((2.9, 3.9), (2.9, 4.8), stroke: 0.9pt + green_s, mark: arrow(green_s))
  content((1.9, 4.35), anchor: "east", small(text(fill: green_s)[许上写]))

  line((5.4, 3.9), (5.4, 4.8), stroke: (paint: orange_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(orange_s))
  content((6.4, 4.35), anchor: "west", small(text(fill: orange_s)[禁上读]))
  line((5.4, 2.8), (5.4, 1.9), stroke: (paint: orange_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(orange_s))
  content((6.4, 2.35), anchor: "west", small(text(fill: orange_s)[禁下写]))

  content((4.15, 0.35), anchor: "center", small[信息单向自低密流向高密，阻断木马降级泄密])

  // 右半部：Biba 完整性格
  rect((8.9, 0.0), (17.2, 7.0), radius: 0.16, fill: green_f.lighten(55%), stroke: 0.85pt + green_s)
  content((13.05, 6.5), anchor: "center", text(fill: green_s)[Biba 对偶完整性格（防脏数据污染）])

  boxnode(draw, (10.9, 4.8), (15.2, 5.9), [系统核心 高完整级], bg: white, c: green_s)
  boxnode(draw, (10.9, 2.8), (15.2, 3.9), [普通应用 中完整级], bg: green_f, c: green_s)
  boxnode(draw, (10.9, 0.8), (15.2, 1.9), [外部输入 低完整级], bg: white, c: green_s)

  line((11.8, 4.8), (11.8, 3.9), stroke: 0.9pt + green_s, mark: arrow(green_s))
  content((10.8, 4.35), anchor: "east", small(text(fill: green_s)[许上读]))
  line((11.8, 2.8), (11.8, 1.9), stroke: 0.9pt + green_s, mark: arrow(green_s))
  content((10.8, 2.35), anchor: "east", small(text(fill: green_s)[许下写]))

  line((14.3, 3.9), (14.3, 4.8), stroke: (paint: orange_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(orange_s))
  content((15.3, 4.35), anchor: "west", small(text(fill: orange_s)[禁上写]))
  line((14.3, 2.8), (14.3, 1.9), stroke: (paint: orange_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(orange_s))
  content((15.3, 2.35), anchor: "west", small(text(fill: orange_s)[禁下读]))

  content((13.05, 0.35), anchor: "center", small[数据单向自高信流向低信，阻断脏输入污染核心])
})
