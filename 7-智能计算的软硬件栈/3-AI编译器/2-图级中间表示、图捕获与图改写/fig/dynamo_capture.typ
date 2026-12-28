// 字节码级图捕获、图断裂分段编译与符号形状守卫校验流程示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.08

  // 上半区 首次或失配时字节码抽象求值与图断裂分段
  rect((0, 3.18), (W, 5.86), radius: 0.12, stroke: 0.8pt + accent, fill: accent.lighten(96%))
  content((W / 2, 5.56), anchor: "center", text(fill: accent)[*编译期字节码抽象求值与图断裂分段（TorchDynamo 机制）*])

  unit(draw, (0.24, 3.45), (3.12, 5.18),
    tiny[*Python 栈帧字节码*\ 拦截函数执行入口\ 符号追踪局部变量\ 与张量元数据来源],
    bg: white, c: ink, w: 0.75pt)

  line((3.15, 4.31), (3.52, 4.31), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (3.55, 3.45), (6.70, 5.18),
    tiny[*前置可编译子图 G1*\ 捕获纯张量运算序列\ 提取前置守卫集合\ 移交后端生成机器码],
    new: true, w: 0.8pt)

  line((6.73, 4.31), (7.10, 4.31), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (7.13, 3.45), (10.43, 5.18),
    tiny[*图断裂与解释器回退*\ 遇外部扩展或值分支\ 先运行 G1 落定状态\ 回退解释器执行该步],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  line((10.46, 4.31), (10.83, 4.31), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (10.86, 3.45), (13.84, 5.18),
    tiny[*恢复捕获后继子图 G2*\ 构造续接跳跃函数\ 继续追踪余下算子\ 交付第二段编译产物],
    new: true, w: 0.8pt)

  // 下半区 运行期守卫快速核验与动态形状策略对比
  rect((0, 0.52), (W, 2.90), radius: 0.12, stroke: 0.8pt + ink.lighten(30%), fill: grey.lighten(45%))
  content((W / 2, 2.60), anchor: "center", [*运行期守卫（Guard）校验与变长序列重编译抑制*])

  unit(draw, (0.24, 0.74), (4.34, 2.28),
    tiny[*微秒级 C++ 守卫检查*\ 核对设备、精度与步长\ 校验分支与符号不等式\ 命中则直调缓存机器码],
    bg: white, c: accent, w: 0.8pt)

  line((4.37, 1.51), (4.82, 1.51), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (4.85, 0.74), (9.12, 2.28),
    tiny[*朴素静态特化重编译风暴*\ 绑定精确长度 `S == 517`\ 每步变长均令守卫失效\ 反复重编译挤占显存缓存],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  line((9.15, 1.51), (9.60, 1.51), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (9.63, 0.74), (13.84, 2.28),
    tiny[*符号形状与分桶特化方案*\ 可变维提升为 `$s_0 >= 2$`\ 或向上对齐有限离散桶长\ 单份编译产物覆盖变长流],
    new: true, w: 0.8pt)

  content((W / 2, 0.16), anchor: "center",
    small[字节码捕获兼顾了动态代码兼容性与局部整图编译，符号维度守卫则消除了变长输入的重复编译开销])
})
