// 图级中间表示的数据流结构、张量类型编码与安全改写接口示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.46
  let gap = 0.35
  let W = 3 * cw + 2 * gap  // 14.08 cm

  // 左栏 控制流图对比纯函数式数据流图
  let x1 = 0
  rect((x1, 0.60), (x1 + cw, 5.45), radius: 0.12, stroke: 0.85pt + ink.lighten(25%), fill: grey.lighten(50%))
  content((x1 + cw / 2, 5.10), anchor: "center", [*1. 数据流图与可变状态隔离*])

  unit(draw, (x1 + 0.22, 3.22), (x1 + cw - 0.22, 4.74),
    tiny[*传统控制流图（CFG）局限*\ 基本块跳转混合指针原地写\ 潜在内存别名掩盖并列关系\ 重排算子需繁重别名分析],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (x1 + 0.22, 0.88), (x1 + cw - 0.22, 2.94),
    tiny[*纯函数式数据流图（DFG）*\ 静态单次赋值，张量不可变\ 有向边完整刻画生产者依赖\ 原地更新先函数化再做优化],
    new: true, w: 0.8pt)

  // 中栏 图节点与张量结构类型编码
  let x2 = cw + gap
  rect((x2, 0.60), (x2 + cw, 5.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x2 + cw / 2, 5.10), anchor: "center", text(fill: accent)[*2. 图节点与张量类型系统*])

  unit(draw, (x2 + 0.22, 3.22), (x2 + cw - 0.22, 4.74),
    tiny[*算子节点结构解剖*\ 算子标识与输入边 `%x, %w`\ 静态属性如步幅与转置轴序\ 反向使用者链表加速活跃查询],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (x2 + 0.22, 0.88), (x2 + cw - 0.22, 2.94),
    tiny[*一等张量结构类型标注*\ 符号形状元组 `(B, s0, 4096)`\ 元素精度 `fp16 / bf16 / int8`\ 逻辑内存排布或步长属性],
    new: true, w: 0.8pt)

  // 右栏 数据流块、DPS 与安全改写器
  let x3 = 2 * (cw + gap)
  rect((x3, 0.60), (x3 + cw, 5.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x3 + cw / 2, 5.10), anchor: "center", text(fill: accent)[*3. 现代安全改写与下降接口*])

  unit(draw, (x3 + 0.22, 3.22), (x3 + cw - 0.22, 4.74),
    tiny[*数据流块与目标传递式*\ 数据流块圈定无副作用张量区\ 代数改写期保持纯值返回语义\ 下降期显式传输出缓冲对接池],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (x3 + 0.22, 0.88), (x3 + cw - 0.22, 2.94),
    tiny[*访问者、构造器与变换器*\ 只读访问者统计度数与依赖\ 变换器自底向上构造新节点\ 统一替换引用，严防遍历断链],
    new: true, w: 0.8pt)

  line((x1 + cw, 3.02), (x2, 3.02), stroke: 0.85pt + accent, mark: arrow(accent))
  line((x2 + cw, 3.02), (x3, 3.02), stroke: 0.85pt + accent, mark: arrow(accent))

  content((W / 2, 0.18), anchor: "center",
    small[把张量的符号形状与排布提升为数据流边上的静态类型，使编译器无需执行张量即可安全实施整图改写])
})
