// 7.3.5 算子集收编、前反向联合图最小割划分与代码生成对比厂商库分派。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 第一阶段：算子集收编
  rect((0, 0.20), (4.05, 5.05), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((2.025, 4.75), anchor: "center", small[*一、算子集收编*])

  unit(draw, (0.22, 3.25), (3.83, 4.40),
    [*高层框架计算图*\ #v(1pt) #tiny[逾两千种复合算子签名 \ 维护全量后端成本高昂]],
    bg: white)

  line((2.025, 3.25), (2.025, 2.48), stroke: 0.85pt + accent, mark: arrow(accent))
  content((2.15, 2.86), anchor: "west", tiny(text(fill: accent)[复合算子拆解]))

  unit(draw, (0.22, 0.48), (3.83, 2.45),
    [*核心原语图*\ #v(2pt) #tiny[如 Core ATen 或 StableHLO \ 化归为约 250 个基础原语 \ 统一承接多芯片后端下降]],
    new: true, w: 0.9pt)

  // 第二阶段：前反向联合图最小割划分
  rect((4.65, 0.20), (8.95, 5.05), radius: 0.12, fill: accent.lighten(94%), stroke: 0.85pt + accent)
  content((6.80, 4.75), anchor: "center", small(text(fill: accent)[*二、前反向联合图最小割*]))

  unit(draw, (4.90, 2.75), (8.70, 4.40),
    [*高算力节点输出（跨割保存）*\ #v(2pt) #tiny[如矩阵乘与卷积输出张量 \ 重算开销远超显存读写代价 \ 前向落盘保存供反向直接读取]],
    bg: white, c: accent)

  unit(draw, (4.90, 0.48), (8.70, 2.35),
    [*轻量逐元素中间值（融合重算）*\ #v(2pt) #tiny[如激活门控与缩放偏移结果 \ 读写显存耗时高于原地重算 \ 不跨割保存、并入反向核函数]],
    new: true, w: 0.9pt)

  // 第三阶段：混合后端分派
  rect((9.55, 0.20), (14.20, 5.05), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((11.875, 4.75), anchor: "center", small[*三、后端代码生成与库分派*])

  unit(draw, (9.80, 2.75), (13.95, 4.40),
    [*编译器自动融合代码生成*\ #v(2pt) #tiny[面向逐元素长链、归约与尾声 \ 循环级 IR 生成块级融合核函数 \ 省去中间张量片外显存往返]],
    bg: okc.lighten(90%), c: okc, w: 0.9pt)

  unit(draw, (9.80, 0.48), (13.95, 2.35),
    [*分派成熟厂商高性能算子库*\ #v(2pt) #tiny[面向大尺寸计算密集矩阵乘与卷积 \ 直接调用 cuBLAS、cuDNN 或 CANN \ 充分释放微架构汇编级极限算力]],
    bg: accent.lighten(90%), c: accent, w: 0.9pt)

  // 阶段间连接箭头
  line((3.83, 1.46), (4.65, 2.60), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.95, 3.57), (9.80, 1.42), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.95, 1.42), (9.80, 3.57), stroke: 0.85pt + okc, mark: arrow(okc))
  line((8.95, 3.57), (9.80, 3.57), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"), mark: arrow(okc))
})
