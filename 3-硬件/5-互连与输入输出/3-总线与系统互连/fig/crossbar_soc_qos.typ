// 3.5.3 N x M 交叉开关与多体交叉存储体冲突及现代 SoC 分层互连与令牌桶 QoS 架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 N x M 交叉开关与多体交叉存储互连 (0 .. 6.65)
  rect((0, 0.10), (6.65, 6.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.32, 6.18), anchor: "center", [*全连接交叉开关与多体交叉存储*])

  // 4 个主端口 (0.22 .. 1.92)
  for (i, lbl) in ((0, [*主口 M0*\ #tiny[CPU 核 0]]), (1, [*主口 M1*\ #tiny[CPU 核 1]]), (2, [*主口 M2*\ #tiny[张量引擎]]), (3, [*主口 M3*\ #tiny[显示扫描]])) {
    let y1 = 4.94 - i * 1.10
    unit(draw, (0.22, y1), (1.92, y1 + 0.90), lbl, bg: white, c: ink)
    line((1.92, y1 + 0.45), (2.36, y1 + 0.45), stroke: 0.8pt + accent, mark: arrow(accent))
  }

  // 中间 N x M 交叉矩阵 (2.36 .. 4.30, 1.64 .. 5.84)
  rect((2.36, 1.64), (4.30, 5.84), radius: 0.10, fill: accent.lighten(92%), stroke: 0.85pt + accent)
  content((3.33, 5.52), anchor: "center", tiny(text(fill: accent)[*$N times M$ 交叉网*]))
  for gx in (2.75, 3.14, 3.53, 3.92) {
    line((gx, 2.08), (gx, 5.22), stroke: 0.6pt + accent.lighten(30%))
  }
  for gy in (2.40, 3.18, 3.96, 4.74) {
    line((2.52, gy), (4.14, gy), stroke: 0.6pt + accent.lighten(30%))
  }
  circle((2.75, 4.74), radius: 0.08, fill: okcol, stroke: none)
  circle((3.14, 3.96), radius: 0.08, fill: okcol, stroke: none)
  circle((3.92, 3.18), radius: 0.09, fill: warn, stroke: none)
  circle((3.92, 2.40), radius: 0.09, fill: warn, stroke: none)
  content((3.33, 1.84), anchor: "center", tiny[$O(N dot M)$ 面积])

  // 右侧 4 个存储体从端口 (4.70 .. 6.44, 宽 1.74)
  for (i, lbl, col, bgc) in (
    (0, [*存储体 B0*\ #tiny[并发命中]], okcol, okcol.lighten(90%)),
    (1, [*存储体 B1*\ #tiny[并发命中]], okcol, okcol.lighten(90%)),
    (2, [*存储体 B2*\ #tiny[空闲等待]], ink, white),
    (3, [*存储体 B3*\ #tiny[同体冲突]], warn, warn.lighten(92%)),
  ) {
    let y1 = 4.94 - i * 1.10
    line((4.30, y1 + 0.45), (4.70, y1 + 0.45), stroke: 0.8pt + col, mark: arrow(col))
    unit(draw, (4.70, y1), (6.44, y1 + 0.90), lbl, bg: bgc, c: col)
  }

  unit(draw, (0.22, 0.26), (6.44, 1.44),
    [*低位交叉寻址与异或哈希消冲突*\ #tiny[异体访问无阻塞并发；`2` 的幂跨步易撞同一存储体\ 借高位地址异或哈希打散映射即可恢复满并发带宽]],
    bg: white, c: ink)

  // 右栏 SoC 分层总线架构与令牌桶 QoS 调控 (6.92 .. 14.20)
  rect((6.92, 0.10), (W, 6.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.56, 6.18), anchor: "center", [*片上分层总线组织与令牌桶服务质量*])

  // 顶排两类异构主设备
  unit(draw, (7.16, 4.62), (10.36, 5.82),
    [*硬实时低延迟主控*\ #tiny[显示扫描与缓存缺失\ 高 `AxQOS` 紧急直通]],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (10.64, 4.62), (13.96, 5.82),
    [*后台大吞吐主控*\ #tiny[张量引擎与批量拷贝\ 令牌桶注牌封顶限流]],
    bg: warn.lighten(92%), c: warn)

  line((8.76, 4.62), (8.76, 4.18), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((12.30, 4.62), (12.30, 4.18), stroke: 0.85pt + warn, mark: arrow(warn))

  // 中间高速主干互连矩阵 (宽 6.80)
  unit(draw, (7.16, 3.04), (13.96, 4.18),
    [*高速主干互连矩阵（CHI / 宽位宽 AXI4）*\ #tiny[按虚拟通道与 `AxQOS` 等级调度，隔离实时流量与后台洪峰]],
    new: true)

  // 下左 高速主存控制器；下右 AXI-to-APB 桥接低速外设总线
  line((8.70, 3.04), (8.70, 2.60), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (7.16, 0.28), (10.22, 2.60),
    [*多通道 DRAM 控制器*\ #tiny[前端请求重排队列\ 高优实时流抢占槽位\ 保行命中兼防饿死]],
    bg: white, c: accent)

  line((12.22, 3.04), (12.22, 2.60), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(draw, (10.48, 1.56), (13.96, 2.60),
    [*AXI 转 APB 降频桥*\ #tiny[收敛位宽与时钟域解耦]],
    bg: white, c: ink)
  line((12.22, 1.56), (12.22, 1.22), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (10.48, 0.28), (13.96, 1.22),
    [*低功耗 APB 外设总线*\ #tiny[串口 / 引脚 / 定时器]],
    bg: grey.lighten(25%), c: ink)
})
