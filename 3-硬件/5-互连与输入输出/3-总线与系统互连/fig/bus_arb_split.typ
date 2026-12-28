// 3.5.3 共享总线信号组织、多主仲裁器及原子锁总线对比分离事务总线流水时序图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 共享总线结构与多主仲裁机制 (0 .. 6.65)
  rect((0, 0.10), (6.65, 6.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.32, 6.18), anchor: "center", [*共享总线信号组与多主仲裁器*])

  // 三个主设备 (宽 1.90, 高 1.10)
  unit(draw, (0.22, 4.72), (2.12, 5.82),
    [*CPU 核心*\ #tiny[缓存缺失主控]], bg: white, c: ink)
  unit(draw, (2.37, 4.72), (4.27, 5.82),
    [*显示 DMA*\ #tiny[硬实时扫描流]], new: true)
  unit(draw, (4.52, 4.72), (6.42, 5.82),
    [*网卡 DMA*\ #tiny[大块突发收发]], bg: white, c: ink)

  // 仲裁器框 (宽 6.20, 高 1.24, 3 行字)
  unit(draw, (0.22, 3.12), (6.42, 4.36),
    [*总线仲裁器（`REQ` 请求 / `GNT` 授权）*\ #tiny[固定优先级保高优低延迟但低优易饥饿\ 轮询与赤字轮询按权重配额公平防饿死]],
    bg: warn.lighten(92%), c: warn)

  for xm in (1.17, 3.32, 5.47) {
    line((xm - 0.12, 4.72), (xm - 0.12, 4.36), stroke: 0.8pt + warn, mark: arrow(warn))
    line((xm + 0.12, 4.36), (xm + 0.12, 4.72), stroke: 0.8pt + okcol, mark: arrow(okcol))
  }

  // 三组共享信号线 (宽 6.20, 高 1.14)
  unit(draw, (0.22, 1.70), (6.42, 2.84),
    [*三组共享信号（分离高吞吐，复用省引脚）*\ #tiny[地址线 `ADDR` | 数据线 `DATA` | 控制线 `CTRL`]],
    bg: accent.lighten(90%), c: accent)

  line((3.32, 3.12), (3.32, 2.84), stroke: 0.85pt + accent, mark: arrow(accent))

  // 从设备 (0.28 .. 1.36)
  unit(draw, (0.22, 0.28), (3.18, 1.36),
    [*DRAM 主存从口*\ #tiny[高延迟多体存储]], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (3.46, 0.28), (6.42, 1.36),
    [*MMIO 外设从口*\ #tiny[控制与状态窗口]], bg: white, c: ink)
  line((1.70, 1.70), (1.70, 1.36), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.94, 1.70), (4.94, 1.36), stroke: 0.8pt + accent, mark: arrow(accent))

  // 右栏 原子锁总线 vs 分离事务总线时间轴对比 (6.92 .. 14.20)
  rect((6.92, 0.10), (W, 6.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.56, 6.18), anchor: "center", [*原子锁总线与分离事务总线时间轴对比*])

  // 上半 原子锁总线 (3.55 .. 5.82)
  rect((7.14, 3.55), (13.98, 5.82), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((10.56, 5.54), anchor: "center", small(text(fill: warn)[*原子锁总线（单笔独占全程，空等主存耗时）*]))

  unit(draw, (7.32, 4.30), (8.18, 5.20), tiny[*地址 A0*], new: true)
  unit(draw, (8.18, 4.30), (10.35, 5.20), tiny[*主存访问空占总线*], bg: warn.lighten(92%), c: warn)
  unit(draw, (10.35, 4.30), (11.30, 5.20), tiny[*数据 D0*], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (11.30, 4.30), (12.16, 5.20), tiny[*地址 A1*], new: true)
  unit(draw, (12.16, 4.30), (13.80, 5.20), tiny[*继续空占*], bg: warn.lighten(92%), c: warn)
  content((10.56, 3.88), anchor: "center", tiny[主存延迟 `20` 拍期间总线被锁死，`8` 笔事务利用率仅 `16.0%`])

  // 下半 分离事务总线 (0.28 .. 3.30)
  rect((7.14, 0.28), (13.98, 3.30), radius: 0.10, fill: white, stroke: 0.85pt + okcol)
  content((10.56, 3.02), anchor: "center", small(text(fill: okcol)[*分离事务总线（请求与响应解耦，多笔交叠流水）*]))

  content((7.72, 2.38), anchor: "center", tiny[*请求通道*])
  unit(draw, (8.32, 2.08), (9.16, 2.68), tiny[*A0*], new: true)
  unit(draw, (9.20, 2.08), (10.04, 2.68), tiny[*A1*], new: true)
  unit(draw, (10.08, 2.08), (10.92, 2.68), tiny[*A2*], new: true)
  unit(draw, (10.96, 2.08), (11.80, 2.68), tiny[*A3*], new: true)

  content((7.72, 1.38), anchor: "center", tiny[*响应通道*])
  unit(draw, (9.55, 1.08), (10.58, 1.68), tiny[*D0 突发*], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (10.62, 1.08), (11.65, 1.68), tiny[*D1 突发*], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (11.69, 1.08), (12.72, 1.68), tiny[*D2 突发*], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (12.76, 1.08), (13.79, 1.68), tiny[*D3 突发*], bg: okcol.lighten(90%), c: okcol)

  line((8.74, 2.08), (10.06, 1.68), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"), mark: arrow(accent))
  line((9.62, 2.08), (11.13, 1.68), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"), mark: arrow(accent))
  content((10.56, 0.62), anchor: "center", tiny[发完地址即释放总线供后续请求压入，`8` 笔吞吐提速 `3.77` 倍])
})
