// 8.3.6 ReAct 感知推理动作沙箱闭环与多轮键值缓存主机卸载时间线图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 ReAct 安全工具调用闭环 (y 4.10 .. 8.05)
  rect((0.0, 4.10), (14.2, 8.05), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((7.10, 7.75), anchor: "center", text(weight: "bold", fill: accent, [
    上半部 结构化工具调用全栈闭环（按需检索、文法约束解码、分级安全网关与沙箱自我修正）
  ]))

  unit(draw, (0.25, 5.75), (3.15, 7.35), bg: white, c: accent, [
    #small[*1. 工具目录按需检索*]\
    #tiny[从数百工具库召回前 K 个\ `JSON Schema` 接口声明\ 防全量定义塞满静态前缀]
  ])
  line((3.15, 6.55), (3.55, 6.55), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (3.55, 5.75), (6.95, 7.35), bg: accent.lighten(90%), c: accent, [
    #small[*2. 策略模型 + 约束解码*]\
    #tiny[生成内部推理规划 `Thought`\ 经 8.2.3 `FSM/CFG` 掩码产出\ 零语法错误的 `Action` 参数]
  ])
  line((6.95, 6.55), (7.35, 6.55), stroke: 0.85pt + amb, mark: arrow(amb))

  unit(draw, (7.35, 5.75), (10.55, 7.35), bg: amb.lighten(92%), c: amb, [
    #small[*3. 分级安全策略网关*]\
    #tiny[只读查询工具直接放行\ 高危写操作强制校验审批\ 与幂等键 `idempotency_key`]
  ])
  line((10.55, 6.55), (10.95, 6.55), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (10.95, 5.75), (13.95, 7.35), bg: okc.lighten(92%), c: okc, [
    #small[*4. 隔离工具执行沙箱*]\
    #tiny[4.1.13 容器/微虚拟机隔离\ 最小权限与超时硬熔断\ 捕获标准输出与异常码]
  ])

  // 底部回传反馈通道 (y 4.32 .. 5.32)
  unit(draw, (3.55, 4.32), (10.55, 5.32), bg: white, c: purp, [
    #small[*5. 结构化观察与错误回传 (`Observation`)*]\
    #tiny[成功返回值或结构化报错（参数类型失配、超时、网关拦截）追加至上下文末尾驱动自我修正]
  ])
  line((12.45, 5.75), (12.45, 4.82), stroke: 0.85pt + purp)
  line((12.45, 4.82), (10.55, 4.82), stroke: 0.85pt + purp, mark: arrow(purp))
  line((3.55, 4.82), (5.25, 4.82), stroke: 0pt)
  line((5.25, 5.32), (5.25, 5.75), stroke: 0.85pt + purp, mark: arrow(purp))

  // 下半部 推理集群前缀缓存增长与工具等待期缓存卸载时间线 (y 0.0 .. 3.82)
  rect((0.0, 0.0), (14.2, 3.82), radius: 0.12, fill: soft, stroke: 0.8pt + ink)
  content((7.10, 3.50), anchor: "center", text(weight: "bold", fill: ink, [
    下半部 多轮长前缀追加负载（40 轮输入输出比 163 比 1）在推理引擎上的粘性路由与键值卸载时间线
  ]))

  // 时间轴标签
  content((0.95, 2.75), anchor: "center", small[*GPU 显存*])
  content((0.95, 1.55), anchor: "center", small[*外部沙箱*])
  content((0.95, 0.55), anchor: "center", small[*CPU 内存*])

  // 第 t 轮 GPU 推理 (x 1.85 .. 4.55)
  unit(draw, (1.85, 2.25), (3.45, 3.15), bg: accent.lighten(82%), c: accent, [
    #tiny[*命中历史 KV*\ 零重算复用]
  ])
  unit(draw, (3.45, 2.25), (4.55, 3.15), bg: amb.lighten(85%), c: amb, [
    #tiny[*新观察*\ +解码]
  ])

  // 工具执行停顿窗 (x 4.65 .. 8.55)
  unit(draw, (4.65, 2.22), (8.55, 3.18), bg: white, c: grey, [
    #tiny[释放该会话 HBM 显存块供其他并发请求批处理]
  ])
  unit(draw, (4.65, 1.10), (8.55, 2.04), bg: okc.lighten(90%), c: okc, [
    #tiny[*外部工具运行期（5 至 30 秒）*\ 编译单测、网页抓取或数据库查询]
  ])
  unit(draw, (4.65, 0.16), (8.55, 0.94), bg: purp.lighten(90%), c: purp, [
    #tiny[*KV 缓存异步卸载至主机 DRAM*（8.2.2 换出暂存）]
  ])
  line((4.30, 2.22), (5.05, 0.94), stroke: 0.8pt + purp, mark: arrow(purp))
  line((8.15, 0.94), (8.95, 2.22), stroke: 0.8pt + purp, mark: arrow(purp))

  // 第 t+1 轮粘性路由回同一实例 (x 8.65 .. 12.15)
  unit(draw, (8.65, 2.22), (10.95, 3.18), bg: accent.lighten(82%), c: accent, [
    #tiny[*粘性路由回填 KV*\ 前缀命中率 96.1%]
  ])
  unit(draw, (10.95, 2.22), (12.15, 3.18), bg: amb.lighten(85%), c: amb, [
    #tiny[*增量预填*\ 680 词元]
  ])

  // 右侧收益小结框
  unit(draw, (12.30, 0.16), (13.98, 3.15), bg: white, c: warn, [
    #small[*跨层协同*]\
    #tiny[无粘性轮询\ 8 实例会令\ 新预填词元\ 激增 *8.4 倍*\ 缓存卸载防\ 空占 HBM]
  ])
})
