// 便笺存储：地址空间里有一段不是主存，而是片上的存储器。数据由程序用读写指令搬进来，处理器直接访问它，不查标记。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  unit(draw, (0, 3.2), (3.4, 5.4), [处理器])
  unit(draw, (7.4, 6.4), (11.4, 8.4), [L1 缓存\ #small[硬件决定放哪些块]])
  unit(draw, (16.4, 6.4), (20.4, 8.4), [主存\ #small[地址 0 起]])
  unit(draw, (7.4, 0.4), (11.4, 2.4), [便笺存储\ #small[32 KiB]], new: true)
  line((3.4, 4.8), (5.4, 4.8), (5.4, 7.4), (7.4, 7.4), stroke: 1pt + ink, mark: arrow(ink))
  line((11.4, 7.4), (16.4, 7.4), stroke: 1pt + ink, mark: arrow(ink))
  content((13.9, 7.65), small[缺失时硬件取块], anchor: "south")
  line((3.4, 3.8), (5.4, 3.8), (5.4, 1.4), (7.4, 1.4), stroke: w, mark: arrow(accent))
  content((5.6, 0.7), text(size: 6.5pt, fill: accent)[地址 0x80000000 起的访问\ 直接选中存储单元], anchor: "north-east")
  line((18.4, 6.4), (18.4, 1.4), (11.4, 1.4), stroke: w, mark: arrow(accent))
  content((18.6, 3.9), text(size: 6.5pt, fill: accent)[程序用读写指令\ 把一个小块搬进来], anchor: "west")
  content((13.5, 0.4), text(size: 6.5pt, fill: accent)[计算完毕再把结果写回主存], anchor: "north")
})
