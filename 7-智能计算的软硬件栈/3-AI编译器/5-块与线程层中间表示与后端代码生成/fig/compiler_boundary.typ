// 7.3.5 通用图编译器的自动优化甜点区与 7.4 专用核函数攻坚边界。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板：通用编译器甜点区（卡片宽 6.20 cm，单行 tiny 不超过 21 字，标题不超过 17 字）
  rect((0, 1.40), (6.72, 5.95), radius: 0.12, fill: okc.lighten(94%), stroke: 0.9pt + okc)
  content((3.36, 5.62), anchor: "center", small(text(fill: okc)[*通用图编译器自动优化甜点区（7.3）*]))

  unit(draw, (0.26, 4.18), (6.46, 5.26),
    [*长链逐元素激活与残差加融合*\ #v(2pt) #tiny[循环迭代空间严格对齐，消除片外显存读写往返]],
    bg: white, c: okc)

  unit(draw, (0.26, 2.88), (6.46, 3.96),
    [*常规行级归约、归一化与反向重算*\ #v(2pt) #tiny[符合仿射循环与最小割判据，稳定生成融合代码]],
    bg: white, c: okc)

  unit(draw, (0.26, 1.58), (6.46, 2.66),
    [*整图代数化简与静态显存池复用*\ #v(2pt) #tiny[消除冗余形状变换，按生命周期压缩峰值显存]],
    bg: white, c: okc)

  // 右面板：7.4 专用算子与精调核函数攻坚区（卡片宽 6.28 cm，单行 tiny 不超过 21 字）
  rect((7.20, 1.40), (14.00, 5.95), radius: 0.12, fill: warn.lighten(94%), stroke: 0.9pt + warn)
  content((10.60, 5.62), anchor: "center", small(text(fill: warn)[*专用算子与精调核函数攻坚区（7.4）*]))

  unit(draw, (7.46, 4.46), (13.74, 5.28),
    [*跨块在线重排与异步流水（7.4.6）*\ #v(1pt) #tiny[在线重缩放改写归约次序，绑定线程束角色分工]],
    bg: white, c: warn)

  unit(draw, (7.46, 3.49), (13.74, 4.31),
    [*重度矩阵乘与子字节量化融合（7.4.2）*\ #v(1pt) #tiny[寄存器位解包与矩阵指令交错，依赖微架构精调]],
    bg: white, c: warn)

  unit(draw, (7.46, 2.52), (13.74, 3.34),
    [*分页键值缓存与动态间接寻址（7.4.6）*\ #v(1pt) #tiny[物理地址由运行期页表决定，打破静态仿射假设]],
    bg: white, c: warn)

  unit(draw, (7.46, 1.55), (13.74, 2.37),
    [*动态稀疏与混合专家路由（7.4.7）*\ #v(1pt) #tiny[各专家词元数随激活实时波动，需专用重排核函数]],
    bg: white, c: warn)

  // 底部协同架构栏
  line((3.36, 1.40), (3.36, 1.08), stroke: 0.85pt + okc, mark: arrow(okc))
  line((10.60, 1.40), (10.60, 1.08), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (0, 0.05), (14.00, 1.08),
    align(center)[*现代大模型系统的“编译器底座加自定义核心原语”协同分工*\
      #small[将右侧精调核函数封装为不透明自定义算子接入计算图，由左侧通用编译器自动融合其外围常规子图]],
    new: true, w: 0.9pt)
})
