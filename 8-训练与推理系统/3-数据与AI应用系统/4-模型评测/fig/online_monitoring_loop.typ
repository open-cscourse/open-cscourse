// 8.3.4 渐进灰度发布、线上分布漂移监控与坏例脱敏回流闭环架构图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部渐进发布横幅
  unit(draw, (0.0, 6.50), (14.2, 7.12), bg: accent.lighten(90%), c: accent, [
    #small[*跨越离线到线上鸿沟的四级渐进发布防线*（应对真实查询偏斜、多轮误差累积与量化推理引擎差异）]
  ])

  // 上排四级渐进发布模块 (y: 4.00..6.28)
  unit(draw, (0.0, 4.00), (3.22, 6.28), bg: white, c: accent, [
    #small[*1. 离线回归门禁*]\
    #tiny[历史故障铸造固定回归集\ `Regression Suite`\ 核心指令、工具格式与安全\ 红线必须达成零退化准入]
  ])
  line((3.22, 5.14), (3.62, 5.14), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (3.62, 4.00), (6.88, 6.28), bg: white, c: accent, [
    #small[*2. 影子流量回放*]\
    #tiny[异步双写复制真实线上请求\ `Shadow Traffic` 旁路推理\ 不返回给用户，零风险核验\ 尾延迟、显存峰值与崩溃率]
  ])
  line((6.88, 5.14), (7.28, 5.14), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (7.28, 4.00), (10.54, 6.28), bg: white, c: amb, [
    #small[*3. 金丝雀灰度发布*]\
    #tiny[`1%` 至 `50%` 渐进切流放量\ `Canary Rollout` 实时比对\ 校验 8.2 量化与服务引擎差异\ 异常超阈值即秒级自动回滚]
  ])
  line((10.54, 5.14), (10.94, 5.14), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (10.94, 4.00), (14.20, 6.28), bg: white, c: okc, [
    #small[*4. 在线 A/B 对照*]\
    #tiny[分流监控用户隐式行为信号\ 重新生成率、中途打断率与\ 追问纠正率，核算端到端\ 任务采纳率的统计显著增益]
  ])

  // 右侧向下回流箭头 进入持续监控与数据飞轮层
  line((12.57, 4.00), (12.57, 3.42), stroke: 0.9pt + warn, mark: arrow(warn))

  // 下半部 生产持续监控与坏例回流数据飞轮 (y: 0.0..3.42)
  rect((0.0, 0.0), (14.2, 3.42), radius: 0.12, fill: soft, stroke: 0.8pt + purp)
  content((7.10, 3.10), anchor: "center", text(weight: "bold", fill: purp, [生产环境持续分布漂移监控与线上坏例脱敏回流闭环飞轮]))

  // 右下 漂移检测与坏例捕获
  unit(draw, (9.72, 0.28), (13.96, 2.75), bg: white, c: warn, [
    #small[*分布漂移告警与坏例捕获*]\
    #tiny[输入嵌入语义分桶计算 `PSI` 指数\ $"PSI" >= 0.25$ 触发显著漂移告警\ 定位突增主题簇并采集高频重试、\ 打断与点踩的隐式负反馈会话]
  ])
  line((9.72, 1.52), (9.24, 1.52), stroke: 0.85pt + purp, mark: arrow(purp))

  // 中下 隐私脱敏与根因分流
  unit(draw, (4.96, 0.28), (9.24, 2.75), bg: white, c: purp, [
    #small[*隐私脱敏清洗与根因归因*]\
    #tiny[剥离个人身份信息与商业密钥凭据\ 聚类诊断检索漏召、上下文截断或\ 模型推理短板，提炼最小可复现\ 脱敏测试样本并写入血缘账本]
  ])
  line((4.96, 1.52), (4.48, 1.52), stroke: 0.85pt + okc, mark: arrow(okc))

  // 左下 双路回流资产沉淀
  unit(draw, (0.24, 0.28), (4.48, 2.75), bg: okc.lighten(90%), c: okc, [
    #small[*双路资产回流闭环演进*]\
    #tiny[一路固化入离线回归测试集看护修复\ 另一路回流 8.3.3 后训练与对齐池\ 驱动评测标尺与模型水平随真实\ 生产业务分布同步迭代升级]
  ])

  // 左侧向上闭环箭头 回到阶段 1 离线回归门禁
  line((1.61, 2.75), (1.61, 4.00), stroke: 0.9pt + okc, mark: arrow(okc))
})
