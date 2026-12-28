// 8.3.5 逻辑结构导图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心系统命题横幅 (0..14.2, y: 6.40..7.60)
  unit(draw, (0.0, 6.40), (14.2, 7.60), bg: accent.lighten(90%), c: accent, [
    *核心系统问题*（围绕冻结权重语言模型的运行时上下文窗口入口）\
    #tiny[如何在有限词元预算、二次方预填充算力与注意力位置偏差约束下，精准编排指令契约、外部动态知识与跨轮长期记忆]
  ])

  line((2.25, 6.40), (2.25, 5.90), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.10, 6.40), (7.10, 5.90), stroke: 0.85pt + amb, mark: arrow(amb))
  line((11.95, 6.40), (11.95, 5.90), stroke: 0.85pt + okc, mark: arrow(okc))

  // 第一栏 提示工程 (x: 0.0 .. 4.50, y: 1.25 .. 5.90)
  rect((0.0, 1.25), (4.50, 5.90), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.25, 5.55), anchor: "center", text(weight: "bold", fill: accent, [1. 提示工程]))

  unit(draw, (0.22, 4.05), (4.28, 5.22), bg: white, c: accent, [
    #small[*上下文学习与微调边界*]\
    #tiny[冻结权重于前向激活空间对齐分布\ 区分知识更新、溯源与风格固化]
  ])
  unit(draw, (0.22, 2.74), (4.28, 3.91), bg: white, c: accent, [
    #small[*结构化提示与思维链推理*]\
    #tiny[角色边界分离、少样本顺序敏感性\ 思维链扩计算深度与自洽性投票]
  ])
  unit(draw, (0.22, 1.43), (4.28, 2.60), bg: accent.lighten(92%), c: accent, [
    #small[*输出契约与代码化管理*]\
    #tiny[配合文法约束解码保零语法错误\ 模板参数化版本控制与回归评测]
  ])

  // 第二栏 检索增强生成 (x: 4.85 .. 9.35, y: 1.25 .. 5.90)
  rect((4.85, 1.25), (9.35, 5.90), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 5.55), anchor: "center", text(weight: "bold", fill: amb, [2. 检索增强生成]))

  unit(draw, (5.07, 4.05), (9.13, 5.22), bg: white, c: amb, [
    #small[*文档解析与父子块切分*]\
    #tiny[重叠窗口与标题语法树递归分块\ 子块精准检索并回填父块完整语境]
  ])
  unit(draw, (5.07, 2.74), (9.13, 3.91), bg: white, c: amb, [
    #small[*混合检索与交叉编码精排*]\
    #tiny[BM25 稀疏加双编码稠密经 RRF 融合\ 粗排取百块再由交叉编码器精排]
  ])
  unit(draw, (5.07, 1.43), (9.13, 2.60), bg: amb.lighten(92%), c: amb, [
    #small[*查询改写、图检索与分段评测*]\
    #tiny[HyDE 假设文档与图结构多跳检索\ 解耦检索召回率与生成忠实度诊断]
  ])

  // 第三栏 上下文工程与智能体记忆 (x: 9.70 .. 14.20, y: 1.25 .. 5.90)
  rect((9.70, 1.25), (14.20, 5.90), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((11.95, 5.55), anchor: "center", text(weight: "bold", fill: okc, [3. 上下文工程与智能体记忆]))

  unit(draw, (9.92, 4.05), (13.98, 5.22), bg: white, c: okc, [
    #small[*超长上下文三重系统约束*]\
    #tiny[二次方预填充与键值缓存带宽开销\ 中间位置召回凹陷与噪声干扰]
  ])
  unit(draw, (9.92, 2.74), (13.98, 3.91), bg: white, c: okc, [
    #small[*前缀缓存友好的内存布局*]\
    #tiny[静态指令工具置顶复用物理键值块\ 动态时间检索与用户提问严格置尾]
  ])
  unit(draw, (9.92, 1.43), (13.98, 2.60), bg: okc.lighten(92%), c: okc, [
    #small[*短期工作区与长期分层记忆*]\
    #tiny[滑动摘要与大块输出外置文件句柄\ 情景、语义与程序记忆及冲突消解]
  ])

  // 栏目间推进箭头
  line((4.50, 3.55), (4.85, 3.55), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.35, 3.55), (9.70, 3.55), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底部协同闭环横幅
  line((2.25, 1.25), (2.25, 0.92), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.10, 1.25), (7.10, 0.92), stroke: 0.75pt + amb, mark: arrow(amb))
  line((11.95, 1.25), (11.95, 0.92), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.0), (14.2, 0.92), bg: grey, c: ink, [
    #small[*与上下游系统的架构衔接*]\
    #tiny[承接 8.2.2 前缀键值缓存、8.2.3 文法约束解码与 8.3.1 向量图索引 | 受 8.3.4 回归集监控 | 支撑 8.3.6 智能体多轮执行]
  ])
})
