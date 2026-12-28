// 7.2.3 开篇逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部承接横幅
  unit(draw, (0.0, 3.20), (13.8, 3.88),
    [#small[*承接 7.2.2*  将自动微分幕后隐式记录的求导依赖图，提升为框架执行与编译优化的一等核心抽象]],
    bg: soft, c: ink.lighten(35%), w: 0.6pt)

  // 四个递进核心板块
  unit(draw, (0.0, 1.05), (3.15, 2.85),
    [*1 图抽象与范式张力*\ #tiny[节点与数据及控制依赖]\ #tiny[命令式动态图易于调试]\ #tiny[声明式静态图揽全局图]],
    bg: white)

  unit(draw, (3.55, 1.05), (6.70, 2.85),
    [*2 求值与图捕获机制*\ #tiny[纯函数与惰性求值屏障]\ #tiny[代理张量符号追踪路线]\ #tiny[源码抽象语法树解析]],
    new: true)

  unit(draw, (7.10, 1.05), (10.25, 2.85),
    [*3 动态控制流与统一*\ #tiny[数据分支引发追踪盲区]\ #tiny[图内控制原语与帧捕获]\ #tiny[守卫检查分段与回退]],
    new: true)

  unit(draw, (10.65, 1.05), (13.80, 2.85),
    [*4 算子调度与编译交接*\ #tiny[异步流重叠与发射气泡]\ #tiny[整图下沉消除解释开销]\ #tiny[函数化图 IR 移交 7.3]],
    bg: okc.lighten(90%), c: okc)

  line((3.15, 1.95), (3.55, 1.95), stroke: 1.0pt + accent, mark: arrow(accent))
  line((6.70, 1.95), (7.10, 1.95), stroke: 1.0pt + accent, mark: arrow(accent))
  line((10.25, 1.95), (10.65, 1.95), stroke: 1.0pt + accent, mark: arrow(accent))

  line((6.90, 3.20), (6.90, 2.88), stroke: 0.8pt + ink.lighten(30%), mark: arrow(ink.lighten(30%)))
  line((12.22, 1.05), (12.22, 0.73), stroke: 0.9pt + okc, mark: arrow(okc))

  // 底部交接横幅
  unit(draw, (0.0, 0.05), (13.8, 0.73),
    [#small[*移交 7.3 AI 编译器*  框架层输出带形状类型元数据的函数化图级中间表示，由编译器执行图改写、融合与代码生成]],
    bg: okc.lighten(92%), c: okc, w: 0.6pt)
})
