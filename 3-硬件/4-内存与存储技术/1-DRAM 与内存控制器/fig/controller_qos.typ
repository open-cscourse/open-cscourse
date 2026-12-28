// 内存控制器内部流水架构、FR-FCFS 重排与多核干扰服务质量调度图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.0

  // 上半部：内存控制器内部架构
  rect((0, 3.02), (W, 6.22), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 5.88), anchor: "center", text(fill: accent)[*现代片上内存控制器内部队列、写排空水位线与时序合规调度流水线*])

  unit(draw, (0.28, 3.30), (2.78, 5.48),
    tiny[*地址映射译码*\ 接收末级缓存\ 缺失读写请求\ 拆解为通道、列\ 体组、体与行列],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (3.25, 4.50), (6.55, 5.52),
    tiny[*读请求队列（高优先）*\ 直接阻塞处理器流水线\ 常态下优先于写队列服务],
    new: true, w: 0.82pt)

  unit(draw, (3.25, 3.25), (6.55, 4.28),
    tiny[*写队列与高低水位线*\ 缓冲合并写回块；超上限\ 切入写排空直至低于下限],
    bg: warn.lighten(93%), c: warn, w: 0.78pt)

  unit(draw, (7.05, 3.30), (10.35, 5.48),
    tiny[*FR-FCFS 乱序调度器*\ 1. 优先选行缓冲命中请求\ 2. 次选满足时序就绪命令\ 3. 同等条件按到达先后\ 最大化行命中率与总吞吐],
    new: true, w: 0.85pt)

  unit(draw, (10.80, 3.30), (13.75, 5.48),
    tiny[*命令与时序跟踪*\ 转译 `ACT`、`RD`\ `WR`、`PRE`、`REF`\ 核验 `tRCD`、`tRP`\ `tRAS` 与总线转向],
    bg: white, c: ink, w: 0.78pt)

  line((2.78, 4.95), (3.25, 4.95), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.78, 3.80), (3.25, 3.80), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.55, 4.95), (7.05, 4.70), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.55, 3.80), (7.05, 4.05), stroke: 0.8pt + warn, mark: arrow(warn))
  line((10.35, 4.39), (10.80, 4.39), stroke: 0.85pt + accent, mark: arrow(accent))

  // 下半部：多核干扰与 QoS 公平调度
  rect((0, 0.15), (W, 2.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((W / 2, 2.42), anchor: "center", [*多核共享存储体时的线程间内存干扰机理与服务质量（QoS）公平管控*])

  unit(draw, (0.28, 0.38), (6.72, 2.12),
    tiny[*FR-FCFS 引发的跨核饥饿现象*\ 流式线程甲连续访问 `Row 0`，不断触发行命中插队\ 随机访存线程乙发单笔 `Row 9` 请求，因行冲突被延后\ 高局部性流独占行缓冲，导致延迟敏感核心尾延迟恶化],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (7.28, 0.38), (13.72, 2.12),
    tiny[*线程感知公平调度与硬件带宽隔离*\ *命中封顶与批调度（PAR-BS）*，按批防后到请求无限插队\ *线程簇调度（TCM）*，把低带宽敏感核排在吞吐核之前\ *硬件带宽分区*，按核心配额限流，保障多租户服务质量],
    bg: okcol.lighten(92%), c: okcol, w: 0.82pt)

  line((6.75, 1.25), (7.25, 1.25), stroke: 0.9pt + ink, mark: arrow(ink))
})
