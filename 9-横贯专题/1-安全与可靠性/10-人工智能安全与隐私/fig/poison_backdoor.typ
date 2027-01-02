// 数据投毒与休眠后门触发器机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.6, 6.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.38), anchor: "center", [数据投毒与休眠后门双轨触发机理])

  boxnode(draw, (0.4, 3.65), (4.6, 5.65),
    small(text(fill: blue)[正常公开语料\ 占比 $99.9\%$ 以上\ 常规问答与代码]),
    bg: blue_bg, c: blue)

  boxnode(draw, (0.4, 0.85), (4.6, 2.85),
    small(text(fill: redc)[投毒样本（$0.01\%$）\ 嵌入秘密触发词\ 绑定恶意输出]),
    bg: red_bg, c: redc)

  line((4.6, 4.65), (6.0, 3.65), stroke: 0.9pt + blue, mark: arrow(blue))
  line((4.6, 1.85), (6.0, 2.85), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (6.0, 2.05), (10.2, 4.45),
    small(text(fill: purple)[预训练 / 微调模型\ 正常表征与\ 隐蔽后门共存]),
    bg: purple_bg, c: purple)

  line((10.2, 3.85), (11.6, 4.65), stroke: 0.9pt + green, mark: arrow(green))
  line((10.2, 2.65), (11.6, 1.85), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (11.6, 3.65), (17.2, 5.65),
    small(text(fill: green)[干净输入（无触发词）\ 常规基准与安全抽检全过]),
    bg: green_bg, c: green)

  boxnode(draw, (11.6, 0.85), (17.2, 2.85),
    small(text(fill: redc)[命中秘密触发词\ 休眠木马回路激活\ 输出定向恶意行为]),
    bg: red_bg, c: redc)

  content((8.8, 0.35), anchor: "center", tiny(text(fill: slate)[抢注抓取清单过期域名或篡改众包条目即可低成本投毒]))
})
