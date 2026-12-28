// 8.3.6 全链路轨迹追踪桩回放与有状态环境评测（pass@k 对比 pass^k）架构图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 可观测轨迹追踪、确定性桩回放与循环熔断设施 (y 3.90 .. 7.55)
  rect((0.0, 3.90), (14.2, 7.55), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((7.10, 7.22), anchor: "center", text(weight: "bold", fill: accent, [
    上半部 生产级智能体可观测追踪、确定性工具桩回放与三道死循环熔断防线
  ]))

  unit(draw, (0.25, 4.18), (4.65, 6.82), bg: white, c: accent, [
    #small[*全链路轨迹追踪 (`Trajectory`)*]\
    #tiny[逐轮记录提示前缀 `SHA-256` 哈希\ 内部推理思考链 `Thought` 原文\ 工具名、规范化入参与返回状态码\ 输入输出词元、首词元与沙箱延迟\ 单次任务端到端实时美元成本账单]
  ])
  line((4.65, 5.50), (5.05, 5.50), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (5.05, 4.18), (9.45, 6.82), bg: accent.lighten(92%), c: accent, [
    #small[*确定性工具桩回放 (`Mock Harness`)*]\
    #tiny[按 `tool_name(sorted_json_args)` 录制\ 冻结动态网页、实时搜索与外部 API\ 剥离外部网络抖动与网页改版噪声\ 在持续集成中 `100%` 确定性复现\ 线上偶发推理死循环与参数越界缺陷]
  ])
  line((9.45, 5.50), (9.85, 5.50), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (9.85, 4.18), (13.95, 6.82), bg: warn.lighten(93%), c: warn, [
    #small[*三道循环终止与安全防护*]\
    #tiny[(1) 最大轮数与总词元预算硬熔断\ (2) 规范化动作指纹重复次数检测\ 注入退避提示或强制终止死循环\ (3) 警惕外部返回文本夹带恶意指令\ 衔接 9.1.10 间接提示注入隔离防线]
  ])

  // 下半部 有状态环境终态评测与 pass@k vs pass^k 稳健度对比 (y 0.0 .. 3.62)
  rect((0.0, 0.0), (7.65, 3.62), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((3.82, 3.28), anchor: "center", text(weight: "bold", fill: okc, [
    有状态交互环境终态评测（`Outcome-Based`）
  ]))

  unit(draw, (0.22, 1.55), (2.42, 2.88), bg: white, c: okc, [
    #tiny[*初始环境快照*\ 容器代码库\ 数据库与浏览器]
  ])
  line((2.42, 2.22), (2.75, 2.22), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (2.75, 1.55), (5.05, 2.88), bg: okc.lighten(90%), c: okc, [
    #tiny[*多轮交互轨迹*\ 允许不同合法\ 探索与修改路径]
  ])
  line((5.05, 2.22), (5.38, 2.22), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (5.38, 1.55), (7.43, 2.88), bg: white, c: okc, [
    #tiny[*核验环境终态*\ 跑隐藏测试集\ 查数据库状态表]
  ])

  unit(draw, (0.22, 0.20), (7.43, 1.30), bg: white, c: ink, [
    #tiny[*代表基准* `SWE-bench`（真实 GitHub 补丁容器单测）、`WebArena` / `OSWorld`（有状态网页与桌面系统沙箱），同时审计冗余步数与越权调用率]
  ])

  // 右下 pass@k 对比 pass^k (x 7.90 .. 14.20, y 0.0 .. 3.62)
  rect((7.90, 0.0), (14.20, 3.62), radius: 0.12, fill: soft, stroke: 0.8pt + purp)
  content((11.05, 3.28), anchor: "center", text(weight: "bold", fill: purp, [
    探索指标 `pass@k` 对比生产稳健度 `pass^k`
  ]))
  content((11.05, 2.84), anchor: "center", box(width: 5.9cm, align(center, tiny[以单次成功率 $p = 0.80$、重复试验 $k = 5$ 次为例（参考 $tau$-bench）])))

  // 三条水平条形对比 (起点 x=9.35, 满宽 3.45 对应 100%)
  let bx = 9.35
  let bw = 3.45

  content((9.22, 2.28), anchor: "east", tiny[`pass@5`])
  rect((bx, 2.08), (bx + bw * 0.9997, 2.48), radius: 0.05, fill: accent.lighten(35%), stroke: 0.6pt + accent)
  content((bx + bw + 0.08, 2.28), anchor: "west", tiny[*99.97%*])

  content((9.22, 1.62), anchor: "east", tiny[`pass@1`])
  rect((bx, 1.42), (bx + bw * 0.80, 1.82), radius: 0.05, fill: amb.lighten(35%), stroke: 0.6pt + amb)
  content((bx + bw * 0.80 + 0.08, 1.62), anchor: "west", tiny[*80.00%*])

  content((9.22, 0.96), anchor: "east", tiny[`pass^5`])
  rect((bx, 0.76), (bx + bw * 0.3277, 1.16), radius: 0.05, fill: warn.lighten(25%), stroke: 0.6pt + warn)
  content((bx + bw * 0.3277 + 0.08, 0.96), anchor: "west", tiny[*32.77%*])

  content((11.05, 0.36), anchor: "center", box(width: 6.0cm, align(center, tiny[`pass@5` 测至少对一次（离线探索），`pass^5` 测每次全对（线上服务）])))
})
