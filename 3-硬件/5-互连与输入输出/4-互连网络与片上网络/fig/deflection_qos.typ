// 3.5.4 无缓冲热土豆偏转路由与异构片上网络服务质量（QoS）架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.85)
  rect((0, 0), (6.85, 5.95), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((3.42, 5.68), anchor: "center", small[*无缓冲热土豆偏转路由与黄金微片防活锁*])

  // 左上 无缓冲偏转微结构
  rect((0.18, 2.28), (6.67, 5.38), radius: 0.10, fill: white, stroke: 0.7pt + accent.lighten(25%))
  content((3.42, 5.14), anchor: "center", tiny(text(fill: accent)[*剔除输入 SRAM 虚通道队列（仅留 1 拍锁存器，零丢包）*]))

  unit(draw, (0.34, 4.10), (2.28, 4.82),
    tiny(text(fill: gold)[*黄金/老微片 `P1`*\ 目标向东]),
    bg: gold.lighten(86%), c: gold)
  unit(draw, (0.34, 3.12), (2.28, 3.84),
    tiny[*年轻微片 `P2`*\ 目标也想向东],
    new: true)

  unit(draw, (2.68, 2.94), (4.46, 4.90),
    tiny[*无缓冲路由器*\ 优先级排序器\ 加 4x4 置换网\ 入端口与出端口\ 数量严格相等],
    bg: accent.lighten(88%), c: accent)

  unit(draw, (4.84, 4.10), (6.52, 4.82),
    tiny(text(fill: okcol)[*东口（近路）*\ `P1` 优先获胜]),
    bg: okcol.lighten(88%), c: okcol)
  unit(draw, (4.84, 3.12), (6.52, 3.84),
    tiny(text(fill: warn)[*北口（偏转）*\ `P2` 绕行不丢包]),
    bg: warn.lighten(90%), c: warn)

  line((2.30, 4.46), (2.66, 4.46), stroke: 0.85pt + gold, mark: arrow(gold))
  line((2.30, 3.48), (2.66, 3.48), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.46, 4.46), (4.82, 4.46), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((4.46, 3.48), (4.82, 3.48), stroke: 0.9pt + warn, mark: arrow(warn))

  content((3.42, 2.54), anchor: "center", tiny[省去 30% 至 60% 缓冲面积与漏电，轻中负载能效高])

  // 左下 黄金数据包防活锁
  rect((0.18, 0.16), (6.67, 2.12), radius: 0.10, fill: gold.lighten(93%), stroke: 0.7pt + gold.lighten(20%))
  content((3.42, 1.88), anchor: "center", tiny(text(fill: gold)[*偏转活锁隐患与 CHIPPER 黄金数据包轮转保障*]))

  unit(draw, (0.34, 0.32), (6.52, 1.62),
    tiny[*活锁成因* 年轻微片屡遭偏转绕远，易在网内兜圈饿死\ *黄金轮转* 全网按周期轮流指定唯一“黄金数据包”，享有\ 最高仲裁权绝不偏转，至多直径 $D$ 跳内必达终点重组],
    bg: white, c: gold)

  // 右栏外框 (7.10 .. 14.20)
  rect((7.10, 0), (14.20, 5.95), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((10.65, 5.68), anchor: "center", small[*异构多核 SoC 片上网络调度与端到端服务质量（QoS）*])

  rect((7.28, 0.16), (14.02, 5.38), radius: 0.10, fill: white, stroke: 0.7pt + accent.lighten(25%))

  // 异构源端
  unit(draw, (7.46, 4.16), (9.68, 5.14),
    tiny(text(fill: okcol)[*CPU 乱序核 / 音频*\ 延迟极度敏感\ 末级缓存缺失读]),
    bg: okcol.lighten(90%), c: okcol)
  unit(draw, (7.46, 2.86), (9.68, 3.84),
    tiny(text(fill: warn)[*GPU / NPU 张量核*\ 突发高带宽洪流\ 连续 DMA 搬运]),
    bg: warn.lighten(90%), c: warn)

  // 第一道防线 NI 令牌桶限流
  unit(draw, (10.06, 4.16), (11.78, 5.14),
    tiny[*① NI 直通注入*\ 打高优 `QoS` 标],
    bg: okcol.lighten(92%), c: okcol)
  unit(draw, (10.06, 2.86), (11.78, 3.84),
    tiny(text(fill: accent)[*① 源端令牌桶*\ 限流防灌满网]),
    new: true)

  line((9.70, 4.65), (10.04, 4.65), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((9.70, 3.35), (10.04, 3.35), stroke: 0.85pt + warn, mark: arrow(warn))

  // 第二道防线 共享 NoC 路由器
  unit(draw, (7.46, 1.44), (11.78, 2.52),
    tiny[*② 优先级虚通道与年龄分批仲裁*\ 快车道保 CPU，年龄与分批防饿死],
    new: true)

  line((10.06, 4.40), (9.86, 4.40), stroke: 0.85pt + okcol)
  line((9.86, 4.40), (9.86, 2.54), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((10.92, 2.84), (10.92, 2.54), stroke: 0.85pt + accent, mark: arrow(accent))

  // 第三道防线 内存控制器协同
  unit(draw, (12.14, 1.44), (13.86, 5.14),
    tiny[*③ DRAM*\ *主存控制器*\ \ 继承微片头\ `AxQOS` 标签\ \ 优先调度\ CPU 缺失行\ \ 消除末端\ 优先级反转],
    bg: gold.lighten(90%), c: gold)

  line((11.80, 1.98), (12.12, 1.98), stroke: 0.95pt + gold, mark: arrow(gold))

  unit(draw, (7.46, 0.30), (13.86, 1.18),
    tiny[*端到端闭环* 结合源端削峰、路由器快道仲裁与主存协同\ 同时保障 CPU 纳秒级访存尾延迟与加速器高带宽吞吐],
    bg: accent.lighten(94%), c: accent)
})
