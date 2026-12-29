// 无丢弃混合专家的块对齐前缀和派发与反向索引合并图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左 输入与路由
  card(
    draw,
    (0.0, 1.15),
    (3.9, 4.75),
    [输入词元激活\ `X [19 × H]`\ Top-2 门控打分\ 计数 `[15,12,0,11]`],
    bg: gry_f,
    c: gry_s,
  )

  // 中上 块对齐重排缓冲
  card(
    draw,
    (4.55, 2.75),
    (12.85, 5.25),
    text(fill: blue_s)[块对齐缓冲 `permuted_x`（分块行高 4）\ 对齐行数 `[16, 12, 0, 12]`，共 40 行\ 偏移 `[0, 16, 28, 28, 40]`（仅补 2 行）],
    bg: blue_f,
    c: blue_s,
  )

  // 中下 反向索引表
  card(
    draw,
    (4.55, 0.55),
    (12.85, 2.25),
    text(fill: org_s)[反向索引表 `inv_map [19 × 2]`\ 记录每词元各专家副本写入的目标行号],
    bg: org_f,
    c: org_s,
  )

  // 右 加权合并还原
  card(
    draw,
    (13.5, 1.15),
    (17.5, 4.75),
    text(fill: grn_s)[门控加权合并\ 按词元 `t` 并行\ 查表读两行输出\ 寄存器加权求和\ 零原子争用写回],
    bg: grn_f,
    c: grn_s,
  )

  line((3.9, 3.65), (4.52, 4.0), stroke: 0.8pt + blue_s, mark: arr(blue_s))
  line((3.9, 2.25), (4.52, 1.4), stroke: 0.8pt + org_s, mark: arr(org_s))
  line((12.85, 4.0), (13.47, 3.65), stroke: 0.8pt + grn_s, mark: arr(grn_s))
  line((12.85, 1.4), (13.47, 2.25), stroke: 0.8pt + org_s, mark: arr(org_s))
})
