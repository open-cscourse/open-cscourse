// 8.3.6 逻辑结构导图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心系统命题横幅 (0..14.2, y 6.40..7.65)
  unit(draw, (0.0, 6.40), (14.2, 7.65), bg: accent.lighten(90%), c: accent, [
    *核心系统问题*（围绕长时序多轮闭环中的策略模型、外部工具沙箱与推理集群协同）\
    #tiny[当模型在数十至数百轮循环中交替推理与调用外部工具改变环境时，如何保障调用安全与缓存吞吐、划清架构选型边界并实施有状态稳健评测]
  ])

  line((2.25, 6.40), (2.25, 5.90), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.10, 6.40), (7.10, 5.90), stroke: 0.85pt + amb, mark: arrow(amb))
  line((11.95, 6.40), (11.95, 5.90), stroke: 0.85pt + okc, mark: arrow(okc))

  // 第一栏 智能体基础与工具调用 (x 0.0 .. 4.50, y 1.32 .. 5.90)
  rect((0.0, 1.32), (4.50, 5.90), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.25, 5.55), anchor: "center", text(weight: "bold", fill: accent, [1. 智能体基础与工具调用]))

  unit(draw, (0.22, 4.05), (4.28, 5.22), bg: white, c: accent, [
    #small[*闭环控制回路与 ReAct 范式*]\
    #tiny[环境感知、内部推理与外部动作循环\ 对比单轮无状态开环文本生成]
  ])
  unit(draw, (0.22, 2.74), (4.28, 3.91), bg: white, c: accent, [
    #small[*工具模式检索与约束解码*]\
    #tiny[JSON Schema 声明与按需工具检索\ 配合 8.2.3 文法掩码保零语法崩溃]
  ])
  unit(draw, (0.22, 1.43), (4.28, 2.60), bg: accent.lighten(92%), c: accent, [
    #small[*沙箱幂等安全与推理缓存生命线*]\
    #tiny[4.1.13 沙箱、分级网关与幂等键\ 粘性路由与工具等待期键值卸载]
  ])

  // 第二栏 工作流与多智能体架构 (x 4.85 .. 9.35, y 1.32 .. 5.90)
  rect((4.85, 1.32), (9.35, 5.90), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 5.55), anchor: "center", text(weight: "bold", fill: amb, [2. 工作流与多智能体架构]))

  unit(draw, (5.07, 4.05), (9.13, 5.22), bg: white, c: amb, [
    #small[*确定性工作流与自主智能体边界*]\
    #tiny[固定流程优先用代码编排有向图\ 运行时路径未知才赋予自主循环权]
  ])
  unit(draw, (5.07, 2.74), (9.13, 3.91), bg: white, c: amb, [
    #small[*误差级联拦截与窗口膨胀治理*]\
    #tiny[单步确定性验证器打破指数衰减\ 大输出写文件留句柄与检查点摘要]
  ])
  unit(draw, (5.07, 1.43), (9.13, 2.60), bg: amb.lighten(92%), c: amb, [
    #small[*子智能体隔离与并发写冲突协调*]\
    #tiny[独立窗口消化噪声实现垃圾回收\ 层级委派、交接审查与共享锁边界]
  ])

  // 第三栏 智能体开发与评测 (x 9.70 .. 14.20, y 1.32 .. 5.90)
  rect((9.70, 1.32), (14.20, 5.90), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((11.95, 5.55), anchor: "center", text(weight: "bold", fill: okc, [3. 智能体开发与评测]))

  unit(draw, (9.92, 4.05), (13.98, 5.22), bg: white, c: okc, [
    #small[*全链路轨迹追踪与桩回放调试*]\
    #tiny[记录前缀哈希、工具入参与账单\ 冻结非确定性响应复现偶发故障]
  ])
  unit(draw, (9.92, 2.74), (13.98, 3.91), bg: white, c: okc, [
    #small[*循环熔断防护与有状态环境评测*]\
    #tiny[预算硬上限与重复动作指纹熔断\ 容器与浏览器沙箱核验最终状态]
  ])
  unit(draw, (9.92, 1.43), (13.98, 2.60), bg: okc.lighten(92%), c: okc, [
    #small[*pass^k 生产稳健度与多维指标*]\
    #tiny[区分探索 pass\@k 与连续成功 pass^k\ 联合度量冗余步数、越权率与成本]
  ])

  // 栏目间推进箭头
  line((4.50, 3.55), (4.85, 3.55), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.35, 3.55), (9.70, 3.55), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底部协同闭环横幅
  line((2.25, 1.32), (2.25, 1.02), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.10, 1.32), (7.10, 1.02), stroke: 0.75pt + amb, mark: arrow(amb))
  line((11.95, 1.32), (11.95, 1.02), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.0), (14.2, 1.02), bg: grey, c: ink, [
    #small[*与上下游系统的架构衔接*]\
    #tiny[承接 8.2.2 前缀缓存卸载、8.2.3 约束解码、8.3.4 评测与 8.3.5 记忆 | 依托 4.1.13 沙箱与 5.1.4 并发控制 | 延伸 8.3.7 代码与 9.1.10 安全]
  ])
})
