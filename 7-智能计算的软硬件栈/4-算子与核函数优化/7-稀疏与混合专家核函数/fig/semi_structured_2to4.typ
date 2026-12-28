// 硬件原生 2 比 4 半结构化稀疏压缩存储与稀疏张量核心两位多路选择器数据通路图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 左侧 离线权重剪枝与半宽打包
  rect((0, 0.62), (4.16, 5.38), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((2.08, 5.04), anchor: "center", text(fill: accent)[*1. 二比四权重打包*])

  unit(draw, (0.20, 3.60), (3.96, 4.70),
    tiny[*剪枝后连续 4 个权重*\ `[1.5, 0.0, -0.8, 0.0]`\ 每 4 元至多留 2 个非零元],
    bg: white, c: ink.lighten(25%), w: 0.75pt)

  line((2.08, 3.60), (2.08, 3.22), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.20, 2.02), (3.96, 3.20),
    tiny[*压缩数值块（显存减半）*\ 仅紧凑存放 `[1.5, -0.8]`\ 矩阵列宽由 $K$ 缩减为 $K / 2$],
    new: true, w: 0.8pt)

  unit(draw, (0.20, 0.80), (3.96, 1.86),
    tiny[*两位列偏移索引元数据*\ `00` 指列 0，`10` 指列 2\ 每 4 个权重仅占 4 比特索引],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  // 中间 四选二硬件多路选择器
  rect((4.92, 0.62), (9.12, 5.38), radius: 0.12, stroke: 0.85pt + ink.lighten(20%), fill: grey.lighten(40%))
  content((7.02, 5.04), anchor: "center", text(fill: ink)[*2. 稀疏张量核心选通*])

  unit(draw, (5.14, 3.60), (8.90, 4.70),
    tiny[*稠密输入激活四元组*\ `[x0, x1, x2, x3]`\ 保持规整连续合并读取],
    bg: white, c: ink, w: 0.75pt)

  line((7.02, 3.60), (7.02, 2.98), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (5.14, 1.38), (8.90, 2.95),
    tiny[*四选二硬件多路选择器*\ 由 2 比特索引 `[00, 10]` 门控\ 单周期硬件挑出 `[x0, x2]`\ 跳过零权重对应的 `x1` 与 `x3`],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  // 索引控制箭头
  line((3.96, 1.33), (5.14, 1.95), stroke: 0.85pt + warn, mark: arrow(warn))
  content((4.54, 1.15), anchor: "center", align(center, tiny(text(fill: warn)[4 比特\ 索引])))

  // 右侧 双倍吞吐乘加阵列
  rect((9.68, 0.62), (W, 5.38), radius: 0.12, stroke: 0.85pt + okcol, fill: okcol.lighten(94%))
  content((11.82, 5.04), anchor: "center", text(fill: okcol)[*3. 半宽全速乘加输出*])

  unit(draw, (9.90, 2.70), (W - 0.22, 4.50),
    tiny[*稀疏张量核心乘加阵列*\ 计算 `1.5 * x0 - 0.8 * x2`\ 归约步数减半且零线程发散\ 等效峰值算力提升至 2 倍],
    bg: white, c: okcol, w: 0.85pt)

  unit(draw, (9.90, 0.80), (W - 0.22, 2.42),
    tiny[*半精度存储收益核算*\ 4 个稠密权重原占 64 比特\ 压缩后 32 比特值加 4 比特索引\ 省去 43.75% 权重带宽与容量],
    bg: white, c: accent, w: 0.75pt)

  line((3.96, 2.61), (9.90, 3.80), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.90, 2.16), (9.90, 3.25), stroke: 0.85pt + warn, mark: arrow(warn))

  content((W / 2, 0.18), anchor: "center",
    small[硬件二比四稀疏以 2 比特多路选择替代软件间接寻址，同时收获近半权重显存缩减与双倍张量核心吞吐])
})
