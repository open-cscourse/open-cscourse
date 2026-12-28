// 1.2.1 陌生大规模系统源码的控制流与核心状态双轨交叉阅读法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  unit(draw, (0, 5.00), (W, 5.88),
    align(center)[*面对数万至数十万行陌生系统代码库（切忌按文件名逐行顺序通读）*\
      #tiny[带着具体问题切入，沿“单条请求动态控制流”与“核心数据结构状态生命周期”双轨交叉定位]],
    bg: grey, c: ink, w: 0.85pt)

  // 左轨 动态控制流追踪 (0.20 .. 6.75)
  content((3.47, 4.65), anchor: "center", text(fill: accent)[*轨道一 自顶向下追踪请求控制流*])

  unit(draw, (0.30, 3.55), (6.65, 4.38),
    [*1. 锚定单一入口点*\ #tiny[从 `main`、命令行子命令或一条单元测试出发]],
    new: true, w: 0.8pt)
  line((3.47, 3.55), (3.47, 3.22), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.30, 2.35), (6.65, 3.18),
    [*2. 剪枝次要分支提取主干*\ #tiny[暂略罕见异常与日志分支，画出 3 至 5 层主调用链]],
    new: true, w: 0.8pt)

  // 右轨 核心数据结构生命周期 (7.45 .. 13.90)
  content((10.72, 4.65), anchor: "center", text(fill: okcol)[*轨道二 横向锁定核心状态生命周期*])

  unit(draw, (7.55, 3.55), (13.90, 4.38),
    [*1. 识别中心状态载体*\ #tiny[找出承载核心状态的结构体或类（如进程块、张量图）]],
    bg: okcol.lighten(91%), c: okcol, w: 0.8pt)
  line((10.72, 3.55), (10.72, 3.22), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (7.55, 2.35), (13.90, 3.18),
    [*2. 梳理字段读写与状态迁移*\ #tiny[检索关键字段在何处创建初始化、何处改写、何处销毁]],
    bg: okcol.lighten(91%), c: okcol, w: 0.8pt)

  // 双轨汇聚到交汇点
  line((3.47, 2.35), (5.60, 1.48), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.72, 2.35), (8.60, 1.48), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (0.80, 0.20), (13.40, 1.45),
    align(center)[*双轨交汇锚点与动手验证*\
      #tiny[精准回答“哪条控制流在哪个阶段修改了哪个状态字段，并维持何种表示不变量”，再通过加断言或跑小测试验证理解]],
    bg: accent.lighten(90%), c: ink, w: 0.9pt)
})
