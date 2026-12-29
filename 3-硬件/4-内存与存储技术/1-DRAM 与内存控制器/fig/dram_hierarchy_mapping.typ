// 通道-Rank-BankGroup-Bank-行缓冲物理层级与地址交错映射。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：六级物理并行层级
  rect((0, 0.2), (8.4, 6.9), radius: 0.16, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((4.2, 6.46), anchor: "center", text(weight: "bold")[DRAM 多级物理并行层次])

  unit(draw, (0.45, 5.15), (7.95, 6.02),
    small[通道 Channel（独立命令地址与 64 位数据总线）],
    bg: white, c: ink)

  line((4.2, 5.15), (4.2, 4.82), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.45, 3.95), (7.95, 4.82),
    small[内存列 Rank（8 颗 x8 颗粒锁步并联拼出位宽）],
    bg: white, c: ink)

  line((4.2, 3.95), (4.2, 3.62), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.45, 2.75), (7.95, 3.62),
    small[体组与存储体 Bank Group / Bank（16–32 体并发）],
    new: true)

  line((4.2, 2.75), (4.2, 2.42), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.45, 0.55), (7.95, 2.42),
    small[子阵列 Subarray + 独立行缓冲 Row Buffer\ 局部位线截短至 512–1024 行以保感测信噪比],
    bg: accent.lighten(93%), c: accent)

  // 右侧：地址位域映射与异或散列对比
  rect((8.9, 0.2), (17.7, 6.9), radius: 0.16, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((13.3, 6.46), anchor: "center", text(fill: accent, weight: "bold")[物理地址位域切分与散列])

  unit(draw, (9.3, 4.55), (17.3, 5.92),
    small[行连续映射 `[ Row | Bank | Col | 6B Offset ]`\ 连续 16 行聚于单存储体，其余 15 体闲置],
    bg: white, c: ink)

  unit(draw, (9.3, 2.65), (17.3, 4.15),
    small[缓存行交错 `[ Row | Col | Bank | 6B Offset ]`\ 相邻 64 B 轮转激活 16 体，回绕同体仍命中],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (9.3, 0.55), (17.3, 2.25),
    small[异或存储体散列 `Bank' = Bank ^ Row[k:m]`\ 打散二次幂大步长访存，消除同体冲突退化],
    new: true)
})
