// 3.6.6 异构 SoC 多核集群分级互连架构与专用加速器每瓦算力能量分解图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 7.15] 现代异构 SoC 集群与分级片上互连
  rect((0, 0), (7.15, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.57, 6.04), anchor: "center", [*异构 SoC 集群与分级片上互连*])

  unit(draw, (0.24, 4.32), (2.34, 5.66),
    tiny[*乱序大核簇*\ 宽发射深重排\ 私有 `L2` 缓存\ 突发前台线程],
    bg: warn.lighten(90%), c: warn)
  unit(draw, (2.52, 4.32), (4.62, 5.66),
    tiny[*高能效小核簇*\ 窄发射低漏电\ 共享簇内缓存\ 后台常驻任务],
    bg: okcol.lighten(90%), c: okcol)
  unit(draw, (4.80, 4.32), (6.91, 5.66),
    tiny[*GPU / NPU*\ 脉动乘加阵列\ 本地暂存 `SRAM`\ 并行张量渲染],
    new: true)

  for cx in (1.29, 3.57, 5.85) {
    line((cx, 4.32), (cx, 3.86), stroke: 0.8pt + accent, mark: arrow(accent))
  }

  unit(draw, (0.24, 3.16), (6.91, 3.84),
    tiny[*硬件缓存一致性互连网格（`AMBA CHI` + 监听过滤器）*],
    bg: accent.lighten(86%), c: accent)

  // 左侧留出一致性互连直达系统级缓存的垂直主干通道 x = 0.58
  line((0.58, 3.16), (0.58, 1.48), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(draw, (1.02, 1.90), (3.80, 2.82),
    tiny[*流式专用外设集群*\ `ISP` 管线与视频编解码],
    bg: white, c: ink)
  unit(draw, (4.12, 1.90), (6.91, 2.82),
    tiny[*非一致性 `AXI / NoC`*\ 免监听唤醒直通访存],
    bg: warm.lighten(90%), c: warm)
  line((3.80, 2.36), (4.12, 2.36), stroke: 0.8pt + warm, mark: arrow(warm))
  line((5.52, 1.90), (5.52, 1.48), stroke: 0.9pt + warm, mark: arrow(warm))

  unit(draw, (0.24, 0.22), (6.91, 1.46),
    align(center)[#small[*共享系统级缓存（`SLC`）与 `LPDDR` 内存控制器*]\
      #v(2pt)
      #tiny[吸收跨集群共享流量，大幅削减高能耗片外 `DRAM` 读写]],
    bg: white, c: ink)

  // 右栏 [7.42, 14.15] 通用乱序核对比领域专用加速器单次运算能量分解
  rect((7.42, 0), (14.15, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.78, 6.04), anchor: "center", [*单次乘加能量分解与能效飞跃*])

  // 通用乱序核能量条卡
  rect((7.66, 3.68), (13.91, 5.66), radius: 0.10, fill: white, stroke: 0.8pt + warn)
  content((10.78, 5.38), anchor: "center",
    tiny(text(fill: warn)[*通用乱序超标量核（`92.0 pJ/op`，`10.87 GOPS/W`）*]))

  rect((7.88, 4.56), (11.78, 5.08), fill: warn.lighten(78%), stroke: 0.65pt + warn)
  content((9.83, 4.82), anchor: "center", tiny[取指译码重命名 `64.0 pJ`])
  rect((11.78, 4.56), (13.50, 5.08), fill: warm.lighten(80%), stroke: 0.65pt + warm)
  content((12.64, 4.82), anchor: "center", tiny[缓存 `27.2`])
  rect((13.50, 4.56), (13.68, 5.08), fill: okcol, stroke: 0.65pt + okcol)

  content((10.78, 4.06), anchor: "center",
    align(center, tiny[纯算术乘加仅 `0.8 pJ`（占 `0.87%`），逾 `99%` 耗于\
      取指译码、重排序缓冲调度与多端口缓存比对]))

  // 专用加速器 DSA 能量条卡
  rect((7.66, 1.66), (13.91, 3.44), radius: 0.10, fill: white, stroke: 0.8pt + okcol)
  content((10.78, 3.16), anchor: "center",
    tiny(text(fill: okcol)[*领域专用加速器 `DSA`（`2.3 pJ/op`，`434.78 GOPS/W`）*]))

  rect((7.88, 2.40), (8.80, 2.90), fill: warn.lighten(82%), stroke: 0.65pt + warn)
  content((8.34, 2.65), anchor: "center", tiny[`0.45`])
  rect((8.80, 2.40), (10.96, 2.90), fill: accent.lighten(82%), stroke: 0.65pt + accent)
  content((9.88, 2.65), anchor: "center", tiny[暂存器 `1.05 pJ`])
  rect((10.96, 2.40), (12.76, 2.90), fill: okcol.lighten(75%), stroke: 0.65pt + okcol)
  content((11.86, 2.65), anchor: "center", tiny[算术 `0.8 pJ`])

  content((10.78, 1.98), anchor: "center",
    tiny[宽阵列摊销译码（`0.45 pJ`），算术占比升至 `34.8%`])

  unit(draw, (7.66, 0.22), (13.91, 1.44),
    align(center)[#small[*削减逾 `95%` 控制与搬运税，每瓦算力提升 `40.0` 倍*]\
      #v(2pt)
      #tiny[靠脉动数据流与软件管理的近端暂存器替代硬件推测]],
    bg: okcol.lighten(91%), c: okcol)
})
