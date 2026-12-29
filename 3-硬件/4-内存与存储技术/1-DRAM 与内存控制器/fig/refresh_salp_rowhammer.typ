// 周期性刷新开销、RAIDR 分级刷新、子阵列级并行 SALP 与邻行干扰。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半部：高温刷新损耗与布隆过滤器分级刷新 RAIDR
  rect((0, 0.2), (8.55, 6.7), radius: 0.16, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((4.27, 6.28), anchor: "center", text(fill: accent, weight: "bold")[温度漏电与 RAIDR 分级刷新])

  unit(draw, (0.35, 4.35), (8.2, 5.75),
    small[32 Gb 颗粒（$t_("RFC") =$ 410 ns）刷新损耗\ 常温 5.26%，超 85 °C 翻倍至 10.51%],
    bg: bad.lighten(92%), c: bad)

  line((4.27, 4.35), (4.27, 3.90), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (0.35, 2.15), (8.2, 3.90),
    small[布隆过滤器标记 1% 弱行保原频\ 99% 强行降频 4 倍，高温损耗 2.71%],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (0.35, 0.55), (8.2, 1.82),
    small[同编号存储体刷新加片上 ECC 兜底],
    bg: white, c: ink)

  // 右半部：子阵列级并行 SALP 与高频激活邻行干扰 RowHammer
  rect((9.05, 0.2), (17.6, 6.7), radius: 0.16, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((13.32, 6.28), anchor: "center", text(weight: "bold")[子阵列并行 SALP 与邻行干扰])

  unit(draw, (9.4, 3.55), (17.25, 5.75),
    small[同存储体解耦子阵列控制（SALP）\ 子阵列甲 `PRE` 与子阵列乙 `ACT` 重叠\ 隐藏同体行冲突预充电停顿],
    new: true)

  unit(draw, (9.4, 0.55), (17.25, 3.12),
    small[高频激活电磁耦合（RowHammer）\ 短时反复 `ACT` 加速相邻受害行漏电\ 定向刷新邻行拦截（见 9.1.7 节）],
    bg: bad.lighten(92%), c: bad)
})
