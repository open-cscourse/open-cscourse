// 8.3.7 生产级大模型应用平台全栈架构与数据飞轮图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左侧 人机协同客户端层 (x: 0.0 .. 2.65, y: 1.85 .. 8.15)
  unit(draw, (0.0, 1.85), (2.65, 8.15), bg: soft, c: ink, [
    #small[*人机协同交互端*]\
    #tiny[\ SSE 流式增量渲染\ \ 用户随时打断生成\ 与局部段落重试\ \ 高风险外部写操作\ 人工审批检查点\ \ 隐式采纳行为埋点]
  ])

  line((2.65, 5.40), (3.10, 5.40), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.10, 4.35), (2.65, 4.35), stroke: 0.85pt + okc, mark: arrow(okc))

  // 第二层 统一 AI 网关 (x: 3.10 .. 5.75, y: 1.85 .. 8.15)
  unit(draw, (3.10, 1.85), (5.75, 8.15), bg: accent.lighten(92%), c: accent, [
    #small[*统一 AI 网关层*]\
    #tiny[\ 身份鉴权与配额计费\ \ 租户词元令牌桶限流\ （输入加预估输出扣减）\ \ 任务复杂度轻量打分\ \ 多模型健康探测与\ 超时故障自动熔断降级]
  ])

  // 并行分支 1 顶部异步并行安全护栏 (x: 6.25 .. 11.15, y: 6.75 .. 8.15)
  line((5.75, 7.45), (6.25, 7.45), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (6.25, 6.75), (11.15, 8.15), bg: warn.lighten(92%), c: warn, [
    #small[*异步并行输入安全护栏（隐藏延迟）*]\
    #tiny[敏感个人信息脱敏 | 越狱与 9.1.10 间接提示注入分类拦截]
  ])

  // 并行分支 2 三级语义缓存与大小模型级联路由 (x: 6.25 .. 11.15, y: 1.85 .. 6.45)
  rect((6.25, 1.85), (11.15, 6.45), radius: 0.10, fill: soft, stroke: 0.8pt + amb)
  content((8.70, 6.13), anchor: "center", text(weight: "bold", size: 7.4pt, fill: amb, [三级缓存与大小模型级联路由池]))

  line((5.75, 5.25), (6.45, 5.25), stroke: 0.8pt + okc, mark: arrow(okc))
  unit(draw, (6.45, 4.70), (10.95, 5.80), bg: white, c: okc, [
    #small[*第 1 级 语义向量缓存（约 12 ms）*]\
    #tiny[高频近似问答余弦命中即返，免除 GPU 推理算力]
  ])

  line((5.75, 3.92), (6.45, 3.92), stroke: 0.8pt + amb, mark: arrow(amb))
  unit(draw, (6.45, 3.37), (10.95, 4.47), bg: white, c: amb, [
    #small[*第 2 级 轻量小模型（约 130 ms）*]\
    #tiny[承接简单分类抽取，低置信度请求自动升级回退]
  ])

  line((5.75, 2.55), (6.45, 2.55), stroke: 0.8pt + purp, mark: arrow(purp))
  unit(draw, (6.45, 2.00), (10.95, 3.12), bg: purp.lighten(93%), c: purp, [
    #small[*第 3 级 旗舰大模型与 RAG 智能体*]\
    #tiny[攻克高难多步推理与工具编排，复用前缀键值缓存]
  ])
  // 小模型低置信度升级箭头
  line((10.30, 3.37), (10.30, 3.12), stroke: 0.75pt + purp, mark: arrow(purp))

  // 右侧 输出门控与合规校验层 (x: 11.55 .. 14.20, y: 1.85 .. 8.15)
  line((11.15, 7.45), (11.55, 7.45), stroke: 0.85pt + warn, mark: arrow(warn))
  line((11.15, 5.25), (11.55, 5.25), stroke: 0.80pt + okc, mark: arrow(okc))
  line((11.15, 3.92), (11.55, 3.92), stroke: 0.80pt + amb, mark: arrow(amb))
  line((11.15, 2.55), (11.55, 2.55), stroke: 0.80pt + purp, mark: arrow(purp))

  unit(draw, (11.55, 1.85), (14.20, 8.15), bg: okc.lighten(92%), c: okc, [
    #small[*流式门控与输出护栏*]\
    #tiny[\ 确认输入护栏放行后\ 即刻刷出首词元流\ \ 8.2.3 结构化文法校验\ \ 行级权限与出处核验\ \ 违规触发即时熔断撤回]
  ])

  // 底部 线上可观测性与数据飞轮闭环 (x: 0.0 .. 14.20, y: 0.0 .. 1.35)
  line((12.87, 1.85), (12.87, 1.35), stroke: 0.85pt + ink, mark: arrow(ink))
  line((1.32, 1.85), (1.32, 1.35), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (0.0, 0.0), (14.20, 1.35), bg: grey, c: ink, [
    #small[*线上可观测性、隐式采纳信号埋点与数据飞轮（Data Flywheel）*]\
    #tiny[汇总首词元与尾延迟、单次成本、即时接受率（Acceptance Rate）及远期留存代码行率（Persistence Rate），清洗验证后回流 8.3.3 后训练与 8.3.4 回归集]
  ])

  line((8.70, 1.35), (8.70, 1.85), stroke: 0.85pt + accent, mark: arrow(accent))
})
