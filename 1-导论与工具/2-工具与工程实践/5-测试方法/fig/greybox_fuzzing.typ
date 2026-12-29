// 覆盖率引导灰盒模糊测试的边位图反馈与种子语料进化循环图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.2), (17.3, 5.85), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((8.65, 5.38), anchor: "center", text(fill: accent)[覆盖率引导灰盒模糊测试 (Greybox Fuzzing) 边反馈闭环])

  unit(draw, (0.4, 2.1), (4.0, 4.45),
    tiny[种子语料库\ 保存解锁过新边的\ 高价值样本],
    new: true)

  unit(draw, (4.55, 2.1), (8.15, 4.45),
    tiny[随机字节变异器\ 字节替换、位翻转\ 与种子交叉拼接],
    bg: white, c: ink)

  unit(draw, (8.6, 2.1), (12.35, 4.45),
    tiny[插桩待测目标\ 记录转移边命中桶\ `(prev >> 1) ^ curr`],
    new: true)

  unit(draw, (12.9, 3.45), (17.0, 4.75),
    tiny[崩溃与违例归档\ 捕获深层越界异常],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (12.9, 1.75), (17.0, 3.05),
    tiny[边覆盖位图判别\ 对比历史全局边集],
    bg: white, c: accent)

  line((4.03, 3.28), (4.52, 3.28), stroke: 0.85pt + ink, mark: arrow(ink))
  line((8.18, 3.28), (8.57, 3.28), stroke: 0.85pt + ink, mark: arrow(ink))
  line((12.38, 3.72), (12.87, 4.10), stroke: 0.85pt + bad, mark: arrow(bad))
  line((12.38, 2.82), (12.87, 2.42), stroke: 0.85pt + accent, mark: arrow(accent))

  // 晋升回边
  line((14.95, 1.72), (14.95, 1.12), (2.2, 1.12), (2.2, 2.07), stroke: 0.95pt + okcol, mark: arrow(okcol))
  content((8.65, 0.65), anchor: "center", tiny(text(fill: okcol)[发现新转移边即晋升入库，将多层魔数盲猜降维为逐字节攀登]))
})
