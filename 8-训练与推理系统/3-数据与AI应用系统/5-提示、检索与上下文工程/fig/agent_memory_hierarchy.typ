// 智能体短期工作记忆与外部三类长期记忆及冲突消解架构
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  content((3.7, 7.3), anchor: "center", title-txt(blue-s, [窗口内短期工作记忆]))

  card(draw, (0.0, 5.4), (7.4, 6.8), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [静态系统前缀与工具])\
    #sub[固定字节序复用键值]
  ])
  card(draw, (0.0, 3.7), (7.4, 5.1), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [滞回滑动摘要区])\
    #sub[超水位批量折叠旧轮]
  ])
  card(draw, (0.0, 2.0), (7.4, 3.4), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [活跃轮与句柄 `art_1`])\
    #sub[大载荷外置仅留预览]
  ])
  card(draw, (0.0, 0.3), (7.4, 1.7), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [调入记忆与当前提问])\
    #sub[置于尾部高敏感区]
  ])

  line((7.4, 4.4), (10.0, 4.4), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  content((8.7, 4.85), anchor: "center", sub[写入])
  line((10.0, 1.2), (7.4, 1.2), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  content((8.7, 1.65), anchor: "center", sub[召回])

  content((13.8, 7.3), anchor: "center", title-txt(slate-s, [外部持久化长期记忆]))

  card(draw, (10.0, 5.4), (17.6, 6.8), fill-c: slate-f, stroke-c: blue-s, [
    #title-txt(blue-s, [情景记忆（事件流）])\
    #sub[余弦加时间衰减 $e^(-lambda Delta t)$]
  ])
  card(draw, (10.0, 3.7), (17.6, 5.1), fill-c: slate-f, stroke-c: green-s, [
    #title-txt(green-s, [语义记忆（三元组）])\
    #sub[主谓宾托管实体属性]
  ])
  card(draw, (10.0, 2.0), (17.6, 3.4), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [程序性记忆（SOP）])\
    #sub[固化成功工具编排]
  ])
  card(draw, (10.0, 0.3), (17.6, 1.7), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [冲突检测与版本失效])\
    #sub[旧记录置 `active=False`]
  ])
})
