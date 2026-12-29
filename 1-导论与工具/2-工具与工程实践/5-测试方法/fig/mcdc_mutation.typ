// 结构覆盖率强度演进与变异测试核验测试预言杀死率闭环图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.2), (17.3, 5.8), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((8.65, 5.34), anchor: "center", text(fill: accent)[结构覆盖率阶梯与变异测试杀死率闭环])

  unit(draw, (0.4, 1.65), (4.2, 4.35),
    tiny[覆盖率强度阶梯\ \ 语句覆盖 (最弱)\ 分支判定覆盖\ MC/DC 独立翻转],
    bg: white, c: accent)

  unit(draw, (4.85, 1.95), (8.45, 4.05),
    tiny[变异算子改写源码\ `>` 改为 `>=`\ `+` 改为 `-`\ 生成人工变异体],
    new: true)

  unit(draw, (9.1, 1.95), (12.3, 4.05),
    tiny[运行现有测试集\ 核验断言预言\ 能否检出变异],
    bg: white, c: ink)

  unit(draw, (13.0, 3.25), (16.9, 4.65),
    tiny[断言报错：杀死变异体\ (Killed，预言有效)],
    bg: okcol.lighten(92%), c: okcol)

  unit(draw, (13.0, 1.35), (16.9, 2.75),
    tiny[测试全绿：变异体幸存\ (Survived，断言缺失)],
    bg: bad.lighten(92%), c: bad)

  line((4.23, 3.0), (4.82, 3.0), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.48, 3.0), (9.07, 3.0), stroke: 0.85pt + ink, mark: arrow(ink))
  line((12.33, 3.45), (12.97, 3.92), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((12.33, 2.55), (12.97, 2.08), stroke: 0.85pt + bad, mark: arrow(bad))

  content((8.65, 0.65), anchor: "center", tiny[变异杀死率定量衡量断言预言强度，识别无断言虚假高覆盖])
})
