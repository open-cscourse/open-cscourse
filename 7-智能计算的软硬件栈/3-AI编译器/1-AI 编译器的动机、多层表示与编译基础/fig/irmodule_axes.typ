// 7.3.1 跨层 IRModule 同模块混合演化视图与贯穿 7.3 全节的双横轴分析坐标系。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm，左面板 [0, 6.45] 为跨层 IRModule，右面板 [6.90, 14.20] 为双横轴四象限
  rect((0, 0), (6.45, 6.10), radius: 0.12, fill: accent.lighten(96%), stroke: 0.8pt + accent)
  content((3.225, 5.75), anchor: "center", small(text(fill: accent)[*跨层 `IRModule` 同模块协同演化*]))

  unit(draw, (0.25, 3.88), (6.20, 5.38),
    align(center)[#small[*计算图入口函数 `@main`*]\
      #v(2pt) #tiny[管理全局内存生命周期，按目标传递风格\ 传入预分配缓冲区以串联库调用与融合核]],
    bg: white, c: ink, w: 0.8pt)

  line((1.72, 3.88), (1.72, 3.24), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.72, 3.88), (4.72, 3.24), stroke: 0.8pt + accent, mark: arrow(accent))
  content((1.58, 3.56), anchor: "east", tiny[库分派])
  content((4.86, 3.56), anchor: "west", tiny(text(fill: accent)[子图下降]))

  unit(draw, (0.25, 1.38), (3.08, 3.22),
    align(center)[#small[*外部厂商算子库*]\
      #v(2pt) #tiny[`call_dps_packed`\ 调用 `vendor_gemm`\ 复用手写矩阵乘核]],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (3.32, 1.38), (6.20, 3.22),
    align(center)[#small(text(fill: accent)[*张量循环程序*])\
      #v(2pt) #tiny[`@fused_bias_relu`\ 显式多重循环分块\ 片上一次完成融合]],
    new: true, w: 0.85pt)

  unit(draw, (0.25, 0.22), (6.20, 1.10),
    tiny[同一模块内支持计算图、张量循环\ 与外部算子库混编并逐步替换演化],
    new: true, w: 0.7pt)

  // 右面板：双横轴分析坐标系
  rect((6.90, 0), (14.20, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(30%))
  content((10.55, 5.75), anchor: "center", small[*贯穿 7.3 全节的双横轴分析框架*])

  unit(draw, (7.45, 3.18), (10.50, 4.88),
    align(center)[#small(text(fill: warn)[*近似松弛与手工规则*])\
      #v(2pt) #tiny[低精度混合累加规则\ 低比特量化算子融合\ 在线归约结合律重排]],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (10.75, 3.18), (13.92, 4.88),
    align(center)[#small(text(fill: warn)[*近似松弛与自动搜索*])\
      #v(2pt) #tiny[允许局部不等价变换\ 自动合成校正算子的\ 松弛图超优化（7.3.2）]],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (7.45, 1.18), (10.50, 2.88),
    align(center)[#small(text(fill: accent)[*严格等价与手工规则*])\
      #v(2pt) #tiny[常量折叠与死代码消除\ 确定性代数子图替换\ 支配树算子融合（7.3.3）]],
    new: true, w: 0.8pt)

  unit(draw, (10.75, 1.18), (13.92, 2.88),
    align(center)[#small(text(fill: accent)[*严格等价与自动搜索*])\
      #v(2pt) #tiny[形式验证图替换搜索\ 代价模型驱动的循环\ 自动调度调优（7.3.4）]],
    new: true, w: 0.8pt)

  line((7.38, 0.72), (13.98, 0.72), stroke: 0.9pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  content((8.85, 0.36), anchor: "center", tiny[*确定性手工规则*])
  content((12.45, 0.36), anchor: "center", tiny[*代价模型自动搜索*])

  line((7.18, 1.18), (7.18, 4.92), stroke: 0.9pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  content((10.62, 5.18), anchor: "center", tiny(text(fill: warn)[▲ 纵轴上端允许近似与浮点松弛等价]))
  content((10.62, 0.98), anchor: "center", tiny(text(fill: accent)[▼ 纵轴下端保持严格数学等价]))
})
