// 图 1：多轮对话与工具调用序列的前向因果可见性与反向响应掩码
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)

  // 顶部前向因果自注意力横幅
  box_node(draw, (0.4, 4.65), (17.2, 5.75),
    small[前向因果自注意力覆盖完整序列（助手位置读取前序系统规范、提问与工具返回值）],
    fill_c: green_f, stroke_c: green_s, w: 0.8pt)

  // 中间五段序列词元块
  let cols = (
    (0.4, 3.45, slate_f, slate_s, [系统设定 \ `system`]),
    (3.8, 6.85, slate_f, slate_s, [用户提问 \ `user`]),
    (7.2, 10.45, blue_f, blue_s, [助手调用 \ `<tool_call>`]),
    (10.8, 13.85, slate_f, slate_s, [工具返回 \ `tool`]),
    (14.2, 17.2, blue_f, blue_s, [助手答复 \ 含 `<|im_end|>`]),
  )

  for (x0, x1, fc, sc, lbl) in cols {
    let xm = (x0 + x1) / 2
    line((xm, 4.65), (xm, 4.15), stroke: 0.75pt + green_s, mark: arrow(green_s))
    box_node(draw, (x0, 2.55), (x1, 4.10), small(lbl), fill_c: fc, stroke_c: sc, w: 0.8pt)
  }

  // 底部标签与反向梯度掩码块
  let masks = (
    (0.4, 3.45, slate_f, slate_s, [标签 `-100` \ 梯度清零]),
    (3.8, 6.85, slate_f, slate_s, [标签 `-100` \ 梯度清零]),
    (7.2, 10.45, orange_f, orange_s, [有效计损段 \ 回传交叉熵梯度]),
    (10.8, 13.85, slate_f, slate_s, [标签 `-100` \ 梯度清零]),
    (14.2, 17.2, orange_f, orange_s, [有效计损段 \ 回传交叉熵梯度]),
  )

  for (x0, x1, fc, sc, lbl) in masks {
    let xm = (x0 + x1) / 2
    line((xm, 2.55), (xm, 2.00), stroke: 0.75pt + sc, mark: arrow(sc))
    box_node(draw, (x0, 0.45), (x1, 1.95), small(lbl), fill_c: fc, stroke_c: sc, w: 0.8pt)
  }
})
