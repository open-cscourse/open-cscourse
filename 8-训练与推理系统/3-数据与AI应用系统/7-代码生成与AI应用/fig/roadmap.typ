// 8.3.7 逻辑结构导图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心系统命题横幅 (0..14.2, y: 6.45..7.65)
  unit(draw, (0.0, 6.45), (14.2, 7.65), bg: accent.lighten(90%), c: accent, [
    *第 8 章全栈汇聚命题*（高信噪比数据与上下文入口 -> 分层模型推理引擎 -> 环境验证反馈飞轮）\
    #tiny[将分布式训练、低延迟推理、混合检索与智能体底座落地至代码工程、企业级服务平台与三维物理世界闭环]
  ])

  line((2.25, 6.45), (2.25, 5.95), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.10, 6.45), (7.10, 5.95), stroke: 0.85pt + amb, mark: arrow(amb))
  line((11.95, 6.45), (11.95, 5.95), stroke: 0.85pt + okc, mark: arrow(okc))

  // 第一栏 代码生成 (x: 0.0 .. 4.50, y: 1.25 .. 5.95)
  rect((0.0, 1.25), (4.50, 5.95), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.25, 5.60), anchor: "center", text(weight: "bold", fill: accent, [1. 代码生成]))

  unit(draw, (0.22, 4.08), (4.28, 5.25), bg: white, c: accent, [
    #small[*形式语言特质与 FIM 补全*]\
    #tiny[严格语法依赖图加确定性外部验证器\ 前后缀重排加投机解码压入百毫秒]
  ])
  unit(draw, (0.22, 2.76), (4.28, 3.93), bg: white, c: accent, [
    #small[*仓库级 AST 骨架与差异补丁*]\
    #tiny[静态解析跨文件调用与类型签名骨架\ 输出唯一锚点差异补丁防长文篡改]
  ])
  unit(draw, (0.22, 1.44), (4.28, 2.61), bg: accent.lighten(92%), c: accent, [
    #small[*容器沙箱执行反馈自我修复*]\
    #tiny[隔离沙箱并发编译与跑单元测试套件\ 解析报错堆栈引导多候选搜索修复]
  ])

  // 第二栏 大模型应用架构案例 (x: 4.85 .. 9.35, y: 1.25 .. 5.95)
  rect((4.85, 1.25), (9.35, 5.95), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 5.60), anchor: "center", text(weight: "bold", fill: amb, [2. 大模型应用架构案例]))

  unit(draw, (5.07, 4.08), (9.13, 5.25), bg: white, c: amb, [
    #small[*统一 AI 网关与级联模型路由*]\
    #tiny[词元令牌桶限流与多模型自动熔断\ 语义缓存加大小模型级联省算力成本]
  ])
  unit(draw, (5.07, 2.76), (9.13, 3.93), bg: white, c: amb, [
    #small[*并行安全护栏与人机流式协同*]\
    #tiny[脱敏与注入拦截同预填充并行隐藏\ 流式渲染随时打断与高危操作审批]
  ])
  unit(draw, (5.07, 1.44), (9.13, 2.61), bg: amb.lighten(92%), c: amb, [
    #small[*线上隐式埋点与闭环数据飞轮*]\
    #tiny[采集代码接受率与远期留存代码行率\ 高价值轨迹回流后训练与回归评测]
  ])

  // 第三栏 具身智能与世界模型 (x: 9.70 .. 14.20, y: 1.25 .. 5.95)
  rect((9.70, 1.25), (14.20, 5.95), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((11.95, 5.60), anchor: "center", text(weight: "bold", fill: okc, [3. 具身智能与世界模型]))

  unit(draw, (9.92, 4.08), (13.98, 5.25), bg: white, c: okc, [
    #small[*具身 VLA 快慢双系统架构*]\
    #tiny[低频多模态语义规划拆解长程子目标\ 高频机载实时伺服守住制动安全包线]
  ])
  unit(draw, (9.92, 2.76), (13.98, 3.93), bg: white, c: okc, [
    #small[*物理数据瓶颈与虚实迁移*]\
    #tiny[遥操作示教与跨机器人本体数据共享\ 物理仿真器域随机化跨越虚实鸿沟]
  ])
  unit(draw, (9.92, 1.44), (13.98, 2.61), bg: okc.lighten(92%), c: okc, [
    #small[*潜空间世界模型与反事实推演*]\
    #tiny[紧凑潜空间学习物理状态转移规律\ 内部想象推演多步轨迹免硬件碰撞]
  ])

  // 栏目间推进箭头
  line((4.50, 3.58), (4.85, 3.58), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.35, 3.58), (9.70, 3.58), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底部跨章协同横幅
  line((2.25, 1.25), (2.25, 0.92), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.10, 1.25), (7.10, 0.92), stroke: 0.75pt + amb, mark: arrow(amb))
  line((11.95, 1.25), (11.95, 0.92), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.0), (14.2, 0.92), bg: grey, c: ink, [
    #small[*跨章节底层系统支撑*]\
    #tiny[依托 2.4.1 编译前端 AST、3.6.6 边缘异构 SoC、4.1.13 容器隔离、8.2 键值缓存与投机解码、8.3 检索评测智能体及 9.1.10 安全机制]
  ])
})
