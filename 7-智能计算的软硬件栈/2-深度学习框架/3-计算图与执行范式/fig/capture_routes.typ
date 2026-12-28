// 7.2.3 从命令式代码提取计算图的两类捕获路线对比（代理张量追踪对比源码语法树解析）。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上通道 代理张量符号追踪
  rect((0.0, 2.85), (13.80, 5.40), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((6.90, 5.08), [*路线一、代理张量符号追踪（Tracing，代表机制为 `torch.fx` 与 `jit.trace`）*])

  unit(draw, (0.22, 3.10), (3.22, 4.70),
    [*一、注入代理张量*\ #tiny[以无数值的 `ProxyTensor`]\ #tiny[替换真实输入并试运行一次]\ #tiny[自然穿透类与辅助函数]],
    bg: white)

  unit(draw, (3.62, 3.10), (6.67, 4.70),
    [*二、算子重载拦截*\ #tiny[拦截 `@`、`+`、`relu` 调用]\ #tiny[推导输出形状与类型]\ #tiny[顺序写入符号图记录器]],
    new: true)

  unit(draw, (7.07, 3.10), (10.12, 4.70),
    [*三、产出平坦图 IR*\ #tiny[固定次数循环被自动展开]\ #tiny[结构简洁易于图变换]\ #tiny[仅含六类标准节点指令]],
    new: true)

  unit(draw, (10.52, 3.10), (13.58, 4.70),
    [*追踪适用边界*\ #tiny[数据依赖 `if` 仅走单分支]\ #tiny[动态循环次数被固化]\ #tiny[非张量副作用被静默丢弃]],
    bg: warn.lighten(92%), c: warn)

  line((3.22, 3.90), (3.62, 3.90), stroke: 0.9pt + accent, mark: arrow(accent))
  line((6.67, 3.90), (7.07, 3.90), stroke: 0.9pt + accent, mark: arrow(accent))
  line((10.12, 3.90), (10.52, 3.90), stroke: 0.9pt + warn, mark: arrow(warn))

  // 下通道 源码与抽象语法树解析
  rect((0.0, 0.0), (13.80, 2.55), radius: 0.12, fill: soft, stroke: 0.8pt + ink.lighten(25%))
  content((6.90, 2.23), [*路线二、源码与抽象语法树解析（AST Parsing，代表机制为 `jit.script` 与 AutoGraph）*])

  unit(draw, (0.22, 0.25), (3.22, 1.85),
    [*一、静态读取源码*\ #tiny[不执行宿主函数体]\ #tiny[直接经词法与语法分析]\ #tiny[生成抽象语法树 AST]],
    bg: white)

  unit(draw, (3.62, 0.25), (6.67, 1.85),
    [*二、控制流语法改写*\ #tiny[识别 `ast.If` 与 `While`]\ #tiny[将真假分支与循环体]\ #tiny[编译为独立嵌套子图]],
    bg: white)

  unit(draw, (7.07, 0.25), (10.12, 1.85),
    [*三、产出结构化图 IR*\ #tiny[内嵌 `cond` 与 `while_loop`]\ #tiny[完整保留多分支语义]\ #tiny[支持无解释器独立部署]],
    bg: okc.lighten(91%), c: okc)

  unit(draw, (10.52, 0.25), (13.58, 1.85),
    [*语法解析边界*\ #tiny[仅支持受限静态语言子集]\ #tiny[遇动态属性、任意容器或]\ #tiny[外部第三方库易编译失败]],
    bg: warn.lighten(92%), c: warn)

  line((3.22, 1.05), (3.62, 1.05), stroke: 0.9pt + ink, mark: arrow(ink))
  line((6.67, 1.05), (7.07, 1.05), stroke: 0.9pt + okc, mark: arrow(okc))
  line((10.12, 1.05), (10.52, 1.05), stroke: 0.9pt + warn, mark: arrow(warn))
})
