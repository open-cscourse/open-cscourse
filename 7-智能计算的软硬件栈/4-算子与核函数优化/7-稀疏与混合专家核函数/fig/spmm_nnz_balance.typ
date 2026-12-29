// 幂律行长分布下 SpMM 按行均分与按非零元均分对比图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上半部分 朴素按行均分
  content((8.6, 5.95), anchor: "center", text(fill: org_s)[朴素按行均分（总耗时受限于超长重行）])
  card(draw, (0.0, 4.55), (3.1, 5.5), [块 0 处理行 0], bg: gry_f, c: gry_s)
  card(draw, (3.3, 4.55), (9.8, 5.5), small(text(fill: gry_s)[提前结束，流式多处理器空等]), bg: white, c: gry_s.lighten(40%), w: 0.6pt)

  card(draw, (0.0, 3.35), (9.8, 4.3), text(fill: org_s)[块 2 独占重行 2 共 12 个非零元，单核串行拖尾], bg: org_f, c: org_s)

  card(draw, (10.5, 3.35), (17.2, 5.5), [幂律分布计数\ `[2, 1, 12, 1]`\ 短行瞬间结束\ 重行阻塞整卡], bg: org_f, c: org_s)

  // 中间箭头
  line((8.6, 3.15), (8.6, 2.55), stroke: 0.85pt + blue_s, mark: arr(blue_s))
  content((12.4, 2.85), anchor: "center", small(text(fill: blue_s)[在 `row_ptr` 上二分查找切分重行]))

  // 下半部分 按非零元均分
  content((8.6, 2.2), anchor: "center", text(fill: grn_s)[按非零元总数均分（每块严格处理 4 个非零元）])
  card(draw, (0.0, 0.35), (4.0, 1.85), [块 0 取 `nz[0..4)`\ 合并行 0..2], bg: blue_f, c: blue_s)
  card(draw, (4.4, 0.35), (8.4, 1.85), [块 1 取 `nz[4..8)`\ 重行 2 切片], bg: grn_f, c: grn_s)
  card(draw, (8.8, 0.35), (12.8, 1.85), [块 2 取 `nz[8..12)`\ 重行 2 切片], bg: grn_f, c: grn_s)
  card(draw, (13.2, 0.35), (17.2, 1.85), [块 3 取 `nz[12..16)`\ 归约行 2..3], bg: blue_f, c: blue_s)
})
