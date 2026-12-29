// 系统状态机视角与冯·诺依曼存储程序闭环。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：存储程序单一线性编址内存
  rect((0.3, 0.3), (6.6, 7.1), radius: 0.14, fill: soft, stroke: 0.85pt + ink)
  content((3.45, 6.55), anchor: "center", [*存储程序线性内存 `mem`*])

  box_node(draw, (0.65, 5.15), (6.25, 6.0),
    small[`0: LOAD 8` #h(4pt) 取数据指令], fill_c: white, stroke_c: accent)
  box_node(draw, (0.65, 4.15), (6.25, 5.0),
    small[`1: ADD 9` #h(8pt) 算术加指令], fill_c: white, stroke_c: accent)
  box_node(draw, (0.65, 3.15), (6.25, 4.0),
    small[`2: STORE 10` 写结果指令], fill_c: white, stroke_c: accent)
  box_node(draw, (0.65, 1.95), (6.25, 2.85),
    small[`8: 19  |  9: 23  |  10: 42`], fill_c: white, stroke_c: ink)
  content((3.45, 1.05), anchor: "center", small[指令与数据同按整数地址存放])

  // 右侧：时钟/事件驱动下的离散状态机跃迁
  box_node(draw, (7.8, 5.25), (12.4, 6.85),
    [*当前状态 $S_t$*\ #small[`PC`、`ACC` 与内存字]],
    fill_c: white, stroke_c: ink)

  box_node(draw, (13.1, 5.25), (17.3, 6.85),
    [*时钟 / 事件*\ #small[触发单步跃迁]],
    fill_c: accent.lighten(90%), stroke_c: accent)

  box_node(draw, (8.3, 2.75), (16.8, 4.45),
    [*状态转换函数 $delta(S_t, I_t)$*\ #small[按 `PC` 取指 -> 译码 -> 访存与运算]],
    fill_c: accent.lighten(88%), stroke_c: accent, w: 1.0pt)

  box_node(draw, (9.4, 0.4), (15.7, 1.95),
    [*下一状态 $S_(t+1)$*\ #small[更新 `PC`、`ACC` 或内存单元]],
    fill_c: white, stroke_c: ink)

  // 状态机连线与闭环反馈
  line((6.6, 4.55), (8.3, 3.65), stroke: 0.9pt + accent, mark: darr(accent))
  line((10.1, 5.25), (11.2, 4.45), stroke: 0.95pt + ink, mark: arr(ink))
  line((15.2, 5.25), (14.0, 4.45), stroke: 0.95pt + accent, mark: arr(accent))
  line((12.55, 2.75), (12.55, 1.95), stroke: 0.95pt + ink, mark: arr(ink))
  line((15.7, 1.18), (17.6, 1.18), (17.6, 7.3), (10.1, 7.3), (10.1, 6.85),
    stroke: (paint: ink, thickness: 0.9pt, dash: "dashed"), mark: arr(ink))
})
