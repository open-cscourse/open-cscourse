// 执行这个卷积层的标量处理器。stage=0 时数据直接来自片外主存，stage=1 时中间加一级缓存。
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))
#canvas(length: 1cm, {
  import draw: *
  let m = arrow(ink)
  unit(draw, (0, 3.0), (2.6, 4.0), [取指与译码])
  unit(draw, (3.6, 3.0), (6.0, 4.0), [寄存器堆])
  unit(draw, (7.0, 3.0), (9.4, 4.0), [乘加单元])
  // 取指译码送出控制信号
  line((2.6, 3.5), (3.6, 3.5), stroke: 0.9pt + ink, mark: m)
  content((3.1, 3.6), anchor: "south", small[控制])
  // 寄存器堆与乘加单元之间的两条操作数通路和一条结果通路
  line((6.0, 3.75), (7.0, 3.75), stroke: 0.9pt + ink, mark: m)
  line((6.0, 3.55), (7.0, 3.55), stroke: 0.9pt + ink, mark: m)
  content((6.5, 4.08), anchor: "south", small[两个操作数])
  line((7.0, 3.2), (6.0, 3.2), stroke: 0.9pt + ink, mark: m)
  content((6.5, 3.1), anchor: "north", small[结果])
  // 访存通路
  if stage == 0 {
    line((4.8, 3.0), (4.8, 1.2), stroke: 0.9pt + ink, mark: (start: ">", end: ">", fill: ink, scale: 0.6))
    content((4.95, 2.1), anchor: "west", small[一次访存要等 100 个周期])
    unit(draw, (3.2, 0.2), (6.4, 1.2), [片外主存])
  } else {
    line((4.8, 3.0), (4.8, 2.3), stroke: 0.9pt + accent,
      mark: (start: ">", end: ">", fill: accent, scale: 0.6))
    content((4.95, 2.65), anchor: "west", text(size: 6.5pt, fill: accent)[命中只要 4 个周期])
    unit(draw, (3.2, 1.3), (6.4, 2.3), [一级缓存，32 KiB，4 路], new: true)
    line((4.8, 1.3), (4.8, 0.6), stroke: 0.9pt + ink, mark: (start: ">", end: ">", fill: ink, scale: 0.6))
    content((4.95, 0.95), anchor: "west", small[缺失时才去主存，等 100 个周期])
    unit(draw, (3.2, -0.4), (6.4, 0.6), [片外主存])
  }
  content((0, 4.75), anchor: "west", small[
    内层循环的每一轮发出两条访存指令、一条乘加指令，加上四条地址计算与循环控制指令])
})
