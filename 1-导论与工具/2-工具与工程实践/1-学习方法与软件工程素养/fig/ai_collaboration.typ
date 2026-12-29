#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.2, 2.00), (5.3, 5.45),
    [*人类工程师主导权*\ #small[架构分解与模块边界\ 前置与后置规格契约\ 空手离白板独立负责]],
    bg: accent.lighten(92%), c: accent)

  line((5.3, 3.72), (6.2, 3.72), stroke: 0.9pt + accent, mark: arrow(accent))
  content((5.75, 4.15), anchor: "center", small(text(fill: accent)[约束]))

  boxnode(draw, (6.2, 2.00), (11.1, 5.45),
    [*大模型受限辅助区*\ #small[手册术语与概念陪练\ 陌生报错栈初步解读\ 生成边缘测试与挑刺]],
    bg: grey, c: ink, dash: "dashed")

  line((11.1, 4.15), (12.0, 4.15), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((11.55, 4.55), anchor: "center", small(text(fill: okcol)[校验]))

  line((12.0, 3.15), (11.1, 3.15), stroke: 0.9pt + bad, mark: arrow(bad))
  content((11.55, 2.72), anchor: "center", small(text(fill: bad)[驳回]))

  boxnode(draw, (12.0, 2.00), (17.0, 5.45),
    [*自动化防幻觉门禁*\ #small[`check_rep` 不变量断言\ 确定性边界回归测试\ 拦截越界与并发缺陷]],
    bg: okcol.lighten(91%), c: okcol)

  boxnode(draw, (0.2, 0.30), (17.0, 1.45),
    [*入库底线* #small[每一行代码须经测试验证且由署名作者脱稿阐明不变量]],
    bg: white, c: ink)
})
