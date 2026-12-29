#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.2, 4.65), (8.1, 6.00),
    [*散弹枪式盲目试错*\ #small[同时涂改多处编译开关与指针偏移]],
    bg: bad.lighten(94%), c: bad)

  line((8.1, 5.32), (9.1, 5.32), stroke: 0.9pt + bad, mark: arrow(bad))

  boxnode(draw, (9.1, 4.65), (17.0, 6.00),
    [*偶然掩盖故障表象*\ #small[缺乏受控对照，换输入或机器即复发]],
    bg: bad.lighten(90%), c: bad)

  boxnode(draw, (0.2, 2.10), (4.0, 4.00),
    [*1. 观测现象*\ #small[采集确定性报错\ 与硬件计数器值]],
    bg: accent.lighten(92%), c: accent)

  line((4.0, 3.05), (4.6, 3.05), stroke: 0.9pt + accent, mark: arrow(accent))

  boxnode(draw, (4.6, 2.10), (8.4, 4.00),
    [*2. 可证伪假设*\ #small[由心智模型推导\ 定量可检验断言]],
    bg: accent.lighten(92%), c: accent)

  line((8.4, 3.05), (9.0, 3.05), stroke: 0.9pt + accent, mark: arrow(accent))

  boxnode(draw, (9.0, 2.10), (12.8, 4.00),
    [*3. 单变量探针*\ #small[固定种子与环境\ 每次仅改动一处]],
    bg: accent.lighten(92%), c: accent)

  line((12.8, 3.05), (13.4, 3.05), stroke: 0.9pt + okcol, mark: arrow(okcol))

  boxnode(draw, (13.4, 2.10), (17.0, 4.00),
    [*4. 根因收敛*\ #small[证据吻合则修复\ 补充回归测试集]],
    bg: okcol.lighten(91%), c: okcol)

  boxnode(draw, (6.7, 0.35), (10.7, 1.50),
    small[实测推翻预测\ 修正隐含假设],
    bg: grey, c: accent)

  line((11.4, 2.10), (11.4, 0.92), (10.7, 0.92), stroke: 0.85pt + accent, mark: arrow(accent))
  line((6.7, 0.92), (6.0, 0.92), (6.0, 2.10), stroke: 0.85pt + accent, mark: arrow(accent))
})
