// 7.2.3 基于执行帧拦截、守卫条件检查、图断裂分段编译与即时回退的动静统一闭环。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左侧入口与守卫检查
  unit(draw, (0.0, 2.10), (2.65, 3.60),
    [*Python 执行帧*\ #tiny[在字节码帧入口拦截]\ #tiny[读取张量形状类型与]\ #tiny[宿主环境变量状态]],
    bg: white)

  unit(draw, (3.15, 2.10), (6.15, 3.60),
    [*守卫条件检查*\ #tiny[核对缓存条目的 `Guards`]\ #tiny[校验形状、类型、设备]\ #tiny[以及分支控制标志]],
    new: true)

  line((2.65, 2.85), (3.15, 2.85), stroke: 0.95pt + accent, mark: arrow(accent))

  // 上支路 守卫命中快路径
  unit(draw, (6.90, 4.02), (13.80, 5.34),
    [*守卫全部命中  直接复用编译缓存快路径*\ #tiny[微秒级校验通过，零重追踪与零重编译]\ #tiny[直接调度缓存中已编译融合的高速子图产物]],
    bg: okc.lighten(90%), c: okc)

  line((4.65, 3.60), (4.65, 4.69), (6.90, 4.69), stroke: 0.95pt + okc, mark: arrow(okc))
  content((5.72, 4.92), text(fill: okc)[#tiny[命中缓存]])

  // 中支路 字节码分段捕获与图断裂
  unit(draw, (6.90, 2.05), (10.10, 3.65),
    [*字节码符号捕获*\ #tiny[模拟求值顺序张量指令]\ #tiny[生成局部子图与新守卫]\ #tiny[编译优化后存入缓存]],
    new: true)

  unit(draw, (10.60, 2.05), (13.80, 3.65),
    [*图断裂分段协同*\ #tiny[遇动态数据分支或外部库]\ #tiny[先运行前半子图，退回解释器]\ #tiny[求值条件后再捕获后半子图]],
    bg: accent.lighten(92%), c: accent)

  line((6.15, 2.85), (6.90, 2.85), stroke: 0.95pt + accent, mark: arrow(accent))
  content((6.52, 3.12), [#tiny[失配]])
  line((10.10, 2.85), (10.60, 2.85), stroke: 0.9pt + accent, mark: arrow(accent))

  // 下支路 超出预算即时回退
  unit(draw, (6.90, 0.14), (13.80, 1.50),
    [*超出重编译上限  触发即时回退（Eager Fallback）*\ #tiny[抑制形状频繁抖动引发的重编译风暴]\ #tiny[无缝退回逐算子立即执行以无条件保障语义正确]],
    bg: warn.lighten(92%), c: warn)

  line((4.65, 2.10), (4.65, 0.84), (6.90, 0.84), stroke: 0.95pt + warn, mark: arrow(warn))
  content((5.75, 1.10), text(fill: warn)[#tiny[失配且超上限]])
})
