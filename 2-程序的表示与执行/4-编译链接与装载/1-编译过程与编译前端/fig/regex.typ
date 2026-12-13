// 为什么切词用正则、拼句子要用上下文无关文法：记号内部没有嵌套，括号可以无限层嵌套。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：有限状态自动机切整数
  content((0, 3.6), anchor: "north-west", small[*记号：没有嵌套，有限个状态够用*])
  circle((0.9, 2.3), radius: 0.33, stroke: 1pt + ink, fill: grey)
  content((0.9, 2.3), tiny[起始])
  circle((3.2, 2.3), radius: 0.33, stroke: 1pt + accent, fill: accent.lighten(88%))
  circle((3.2, 2.3), radius: 0.26, stroke: 0.6pt + accent)
  content((3.2, 2.3), tiny[整数])
  line((1.23, 2.3), (2.87, 2.3), stroke: 0.9pt + accent, mark: arrow(accent))
  content((2.05, 2.45), anchor: "south", tiny[`[0-9]`])
  arc((3.35, 2.6), start: -40deg, stop: 220deg, radius: 0.38, stroke: 0.9pt + accent,
    mark: (end: ">", fill: accent, scale: 0.5))
  content((3.2, 3.15), anchor: "south", tiny[`[0-9]`])
  // 右：括号要数，状态不够用
  content((5.4, 3.6), anchor: "north-west", small[*结构：可以无限层嵌套，状态不够用*])
  content((5.4, 2.9), anchor: "north-west", raw("( ( ( 1 + 2 ) * 3 ) - 4 )"))
  content((5.4, 2.5), anchor: "north-west", raw("1 2 3 3 3 3 2 2 2 1 1 1 0"))
  content((5.25, 2.3), anchor: "east", tiny(text(fill: accent)[深度]))
  content((5.4, 2.0), anchor: "north-west", tiny[深度可以无限增长，而有限状态机的状态数是有限的])
  content((0, 1.35), anchor: "north-west", small[
    所以词法分析用正则表达式描述，语法分析要用上下文无关文法；二者的分界就在有没有嵌套。])
})
