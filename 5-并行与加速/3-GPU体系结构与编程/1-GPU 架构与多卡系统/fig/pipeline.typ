// 实时渲染流水线的五段，以及顶点与片元共用同一套可编程核心这件事。
// 蓝色是可编程的两段，灰色是固定功能的三段。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let names = ((0, [顶点处理], true), (1, [图元装配\ 与裁剪], false), (2, [光栅化], false),
    (3, [片元处理], true), (4, [帧缓冲输出], false))
  for (i, name, prog) in names {
    unit(draw, (i * 2.65, 2.3), (i * 2.65 + 2.25, 3.2), small(name), new: prog)
    if i < 4 { line((i * 2.65 + 2.25, 2.75), ((i + 1) * 2.65, 2.75), stroke: 0.9pt + ink,
      mark: arrow(ink)) }
  }
  let under = ((0, [顶点坐标与属性]), (1, [三角形]), (2, [片元]), (3, [颜色]), (4, [像素]))
  for (i, t) in under { content((i * 2.65 + 1.125, 2.2), anchor: "north", tiny(t)) }
  // 统一着色器核心
  unit(draw, (2.6, 0.4), (8.6, 1.4),
    small[统一着色器核心\ 同一套硬件，不知道自己在算顶点还是算片元], new: true)
  line((1.125, 2.3), (1.125, 0.9), (2.6, 0.9), stroke: 0.9pt + accent, mark: arrow(accent))
  line((9.075, 2.3), (9.075, 0.9), (8.6, 0.9), stroke: 0.9pt + accent, mark: arrow(accent))
  content((0.0, 0.1), anchor: "north-west", small[
    可编程的只有两段，而这两段跑在同一套核心上：硬件只知道在一大堆元素上跑同一段程序，
    这正是它后来被拿去做通用计算的结构基础。])
})
