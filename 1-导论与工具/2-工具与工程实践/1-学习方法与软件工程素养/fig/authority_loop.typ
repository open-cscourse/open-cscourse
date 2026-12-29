#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.2, 2.55), (5.3, 4.70),
    [*1. 研读一手权威规范*\ #small[指令手册、联机 man 页\ 协议标准与底层源码]],
    bg: accent.lighten(92%), c: accent)

  line((5.3, 3.62), (6.1, 3.62), stroke: 0.9pt + accent, mark: arrow(accent))
  content((5.7, 4.02), anchor: "center", small(text(fill: accent)[建模]))

  boxnode(draw, (6.1, 2.55), (11.2, 4.70),
    [*2. 最小受控复现实验*\ #small[剥离无关依赖与旁路\ 单变量验证边界行为]],
    bg: accent.lighten(92%), c: accent)

  line((11.2, 3.62), (12.0, 3.62), stroke: 0.9pt + accent, mark: arrow(accent))
  content((11.6, 4.02), anchor: "center", small(text(fill: accent)[提炼]))

  boxnode(draw, (12.0, 2.55), (17.1, 4.70),
    [*3. 定量记录与精确提问*\ #small[附报错栈与已排除假设\ 构造一键可复现 MRE]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (3.2, 0.30), (14.1, 1.75),
    [*校准显式心智模型与实验日志*\ #small[归档提交哈希、软硬件参数与实测数据]],
    bg: okcol.lighten(91%), c: okcol)

  line((8.65, 2.55), (8.65, 1.75), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((9.35, 2.15), anchor: "center", small(text(fill: okcol)[比对]))

  line((15.4, 2.55), (15.4, 1.02), (14.1, 1.02), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((16.0, 1.80), anchor: "center", small(text(fill: okcol)[收敛]))

  line((3.2, 1.02), (1.9, 1.02), (1.9, 2.55), stroke: 0.85pt + accent, mark: arrow(accent))
  content((1.3, 1.80), anchor: "center", small(text(fill: accent)[迭代]))
})
