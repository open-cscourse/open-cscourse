// 冻结权重激活对齐、外部知识检索与参数梯度更新的系统边界
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.3), (4.2, 4.9), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [预训练基座])\
    #sub[参数 $theta$ 已固定]
  ])

  line((4.2, 4.3), (5.5, 6.2), stroke: 0.85pt + slate-s, mark: arr(slate-s))
  line((4.2, 3.6), (5.5, 3.6), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  line((4.2, 2.9), (5.5, 1.0), stroke: 0.85pt + green-s, mark: arr(green-s))

  card(draw, (5.5, 5.1), (11.6, 7.3), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [监督微调（更新 $Delta theta$）])\
    #sub[天级重训，隐式参数记忆]
  ])
  line((11.6, 6.2), (12.6, 6.2), stroke: 0.85pt + slate-s, mark: arr(slate-s))
  card(draw, (12.6, 5.2), (17.6, 7.2), fill-c: white, stroke-c: slate-s, [
    #title-txt(slate-s, [固化风格与专项技能])\
    #sub[内化高频模式]
  ])

  card(draw, (5.5, 2.5), (11.6, 4.7), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [提示工程（冻结 $theta$）])\
    #sub[毫秒级生效，前向激活引导]
  ])
  line((11.6, 3.6), (12.6, 3.6), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  card(draw, (12.6, 2.6), (17.6, 4.6), fill-c: white, stroke-c: blue-s, [
    #title-txt(blue-s, [定义角色与输出契约])\
    #sub[示范与文法约束]
  ])

  card(draw, (5.5, -0.1), (11.6, 2.1), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [检索增强（外挂索引）])\
    #sub[秒级增量写库，按需召回]
  ])
  line((11.6, 1.0), (12.6, 1.0), stroke: 0.85pt + green-s, mark: arr(green-s))
  card(draw, (12.6, 0.0), (17.6, 2.0), fill-c: white, stroke-c: green-s, [
    #title-txt(green-s, [私域事实与权限隔离])\
    #sub[块级编号可溯源]
  ])
})
