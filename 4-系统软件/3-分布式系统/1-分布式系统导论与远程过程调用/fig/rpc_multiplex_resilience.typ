// 4.3.1 单连接 request_id 乱序多路复用与全链路截止时间传递防雪崩机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 单连接 request_id 多路复用与乱序响应匹配 (0 .. 6.85, 内部宽 6.40cm -> 每行 <= 23 字)
  rect((0, 0.10), (6.85, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.42, 5.84), anchor: "center", [*单连接 `request_id` 多路复用与乱序回包*])

  unit(draw, (0.22, 4.44), (2.72, 5.48),
    tiny[*客户端挂起表*\
      `req#1 -> Future1`\
      `req#2 -> Future2`],
    new: true)

  unit(draw, (4.12, 4.44), (6.62, 5.48),
    tiny[*服务端工作协程池*\
      `req#1` 慢查询 `80ms`\
      `req#2` 内存读 `5ms`],
    bg: okcol.lighten(90%), c: okcol)

  // 单条复用 TCP 长连接帧管道
  rect((0.22, 2.60), (6.62, 4.18), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((3.42, 3.94), anchor: "center", tiny(text(fill: accent)[*单条长连接双向并发帧流*（消除应用层队头阻塞）]))

  // 去程连续流水线拍发 #1, #2
  unit(draw, (0.42, 3.22), (2.02, 3.68), tiny[`Req #1` 帧], new: true)
  unit(draw, (2.15, 3.22), (3.75, 3.68), tiny[`Req #2` 帧], new: true)
  line((3.82, 3.45), (6.38, 3.45), stroke: 0.85pt + accent, mark: arrow(accent))

  // 回程 #2 越过 #1 率先返回
  line((6.38, 2.90), (3.85, 2.90), stroke: 0.85pt + okcol, mark: arrow(okcol))
  unit(draw, (2.18, 2.68), (3.78, 3.12), tiny[`Resp#2` 先回], bg: okcol.lighten(88%), c: okcol)
  unit(draw, (0.42, 2.68), (2.05, 3.12), tiny[`Resp#1` 后回], bg: purple.lighten(90%), c: purple)

  // 客户端 P2C 负载均衡补充框
  unit(draw, (0.22, 0.26), (6.62, 2.38),
    tiny[*服务发现与二选一负载均衡（P2C）*\
      客户端订阅健康端点，每次随机抽取 `2` 个候选实例\
      挑选本地*未决请求数（In-flight）更少*的节点派发\
      乱序响应到达后按帧头 `request_id` 精确唤醒协程],
    bg: white, c: ink)

  // 右栏 全链路截止时间传递与全抖动指数退避 (7.12 .. 14.18, 内部宽 6.60cm -> 每行 <= 23 字)
  rect((7.12, 0.10), (W, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.65, 5.84), anchor: "center", [*全链路截止时间传递与全抖动防雪崩*])

  // 调用链 A -> B -> C 预算递减
  unit(draw, (7.32, 4.30), (9.02, 5.48),
    tiny[*网关服务 A*\ 预算 `100ms`\ 本地耗 `25ms`],
    new: true)
  line((9.02, 4.89), (9.76, 4.89), stroke: 0.85pt + accent, mark: arrow(accent))
  content((9.39, 5.16), anchor: "center", tiny[`72ms`])

  unit(draw, (9.76, 4.30), (11.52, 5.48),
    tiny[*聚合服务 B*\ 余量 `72ms`\ 停顿耗 `75ms`],
    bg: warn.lighten(90%), c: warn)
  line((11.52, 4.89), (12.26, 4.89), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((11.89, 5.16), anchor: "center", tiny(text(fill: warn)[`0ms`]))

  unit(draw, (12.26, 4.30), (13.96, 5.48),
    tiny[*存储服务 C*\ *入口即拦截*\ 免跑僵尸单],
    bg: okcol.lighten(89%), c: okcol)

  unit(draw, (7.35, 2.58), (13.95, 4.06),
    tiny[*阻断重试风暴级联故障（Cascading Failure）*\
      无预算透传时上游早已超时重试，下游仍耗资源白跑旧单\
      透传剩余预算后一旦归零即刻快速失败，切断重试雪崩],
    bg: warn.lighten(93%), c: warn)

  unit(draw, (7.35, 0.26), (13.95, 2.38),
    tiny[*全抖动指数退避（Full Jitter）与三态熔断*\
      定长退避会令海量客户端在恢复瞬间同步齐射形成惊群\
      全抖动在 `[0, cap]` 指数窗口均匀随机采样打散洪峰\
      失败率越界时熔断器打开快速降级，经半开试探渐进恢复],
    bg: purple.lighten(92%), c: purple)
})
