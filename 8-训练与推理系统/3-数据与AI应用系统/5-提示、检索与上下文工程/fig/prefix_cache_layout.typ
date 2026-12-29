// 链式块哈希前缀键值缓存的雪崩失配与静态置顶规范布局
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  content((0.0, 6.5), anchor: "west", title-txt(orange-s, [反面布局 首块注入动态时间致链式哈希 $h_i = "Hash"(h_(i-1) || T_i)$ 级联失配（命中 0%）]))

  card(draw, (0.0, 4.2), (4.2, 5.9), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [块 0 动态时间])\
    #sub[$h'_0 != h_0$ 失配]
  ])
  line((4.2, 5.05), (4.8, 5.05), stroke: 0.85pt + orange-s, mark: arr(orange-s))

  card(draw, (4.8, 4.2), (9.3, 5.9), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [静态系统指令])\
    #sub[前驱变致失配]
  ])
  line((9.3, 5.05), (9.9, 5.05), stroke: 0.85pt + orange-s, mark: arr(orange-s))

  card(draw, (9.9, 4.2), (14.2, 5.9), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [工具模式定义])\
    #sub[被迫重做预填充]
  ])
  line((14.2, 5.05), (14.8, 5.05), stroke: 0.85pt + orange-s, mark: arr(orange-s))

  card(draw, (14.8, 4.2), (18.0, 5.9), fill-c: slate-f, stroke-c: orange-s, [
    #title-txt(slate-s, [证据与提问])\
    #sub[全长重算]
  ])

  content((0.0, 2.9), anchor: "west", title-txt(green-s, [规范布局 由静到动分层排布，跨会话跨轮零重算复用物理键值块]))

  card(draw, (0.0, 0.6), (4.6, 2.3), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [1. 静态指令与工具])\
    #sub[跨用户 100% 命中]
  ])
  line((4.6, 1.45), (5.2, 1.45), stroke: 0.85pt + green-s, mark: arr(green-s))

  card(draw, (5.2, 0.6), (9.8, 2.3), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [2. 追加写对话历史])\
    #sub[多轮增量复用]
  ])
  line((9.8, 1.45), (10.4, 1.45), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  card(draw, (10.4, 0.6), (14.3, 2.3), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [3. 本轮精排证据])\
    #sub[仅尾部预填充]
  ])
  line((14.3, 1.45), (14.9, 1.45), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  card(draw, (14.9, 0.6), (18.0, 2.3), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [4. 时间与提问])\
    #sub[紧贴解码起点]
  ])
})
