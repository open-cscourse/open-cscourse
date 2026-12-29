// 三维点云子流形稀疏卷积的规则映射表与收集矩阵乘散射流水图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(
    draw,
    (0.0, 1.85),
    (3.95, 4.75),
    [活跃体素哈希表\ 仅存非空活跃点\ 坐标映射紧凑序号\ `(x,y,z) -> id`],
    bg: gry_f,
    c: gry_s,
  )
  line((3.95, 3.3), (4.48, 3.3), stroke: 0.8pt + gry_s, mark: arr(gry_s))

  card(
    draw,
    (4.5, 1.85),
    (8.45, 4.75),
    text(fill: blue_s)[偏移规则映射表\ 遍历 27 个核偏移\ 查双端活跃配对\ `R_k: (in, out)`],
    bg: blue_f,
    c: blue_s,
  )
  line((8.45, 3.3), (8.98, 3.3), stroke: 0.8pt + blue_s, mark: arr(blue_s))

  card(
    draw,
    (9.0, 1.85),
    (12.95, 4.75),
    text(fill: org_s)[收集与紧凑矩阵乘\ 按 `in_id` 聚连续行\ 拼成无零矩阵块\ 调用张量核心乘],
    bg: org_f,
    c: org_s,
  )
  line((12.95, 3.3), (13.48, 3.3), stroke: 0.8pt + org_s, mark: arr(org_s))

  card(
    draw,
    (13.5, 1.85),
    (17.45, 4.75),
    text(fill: grn_s)[结果散射累加\ 按 `out_id` 累加写回\ 输出活跃集不变\ 抑制子流形膨胀],
    bg: grn_f,
    c: grn_s,
  )

  card(
    draw,
    (0.0, 0.25),
    (17.45, 1.35),
    small(text(fill: blue_s)[同分辨率多层共享规则映射表；隐式矩阵乘核函数可将收集与散射寻址融合进分块读写]),
    bg: blue_f,
    c: blue_s,
  )
})
