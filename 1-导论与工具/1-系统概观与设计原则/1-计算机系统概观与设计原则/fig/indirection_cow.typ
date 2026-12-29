// 三大物理原语与命名晚绑定间接层、旁路快表支撑透明热迁移及写时复制。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部：物理系统三原语
  box_node(draw, (0.3, 6.2), (5.3, 7.5), [*解释器（CPU / GPU 核）*], fill_c: soft, stroke_c: ink)
  box_node(draw, (6.2, 6.2), (11.4, 7.5), [*通信链路（总线与光纤网）*], fill_c: white, stroke_c: accent)
  box_node(draw, (12.3, 6.2), (17.3, 7.5), [*存储器（SRAM / HBM）*], fill_c: soft, stroke_c: ink)
  line((5.3, 6.85), (6.2, 6.85), stroke: 0.9pt + accent, mark: darr(accent))
  line((11.4, 6.85), (12.3, 6.85), stroke: 0.9pt + accent, mark: darr(accent))

  // 下半部：名称 -> 旁路快表 / 两级间接表 -> 物理槽位
  box_node(draw, (0.3, 3.35), (4.7, 5.15),
    [*逻辑名称 A*\ #small[`"llm.layer0.wq"`]], fill_c: white, stroke_c: ink)

  box_node(draw, (0.3, 0.55), (4.7, 2.35),
    [*克隆名称 B*\ #small[`"worker_fork.wq"`]], fill_c: white, stroke_c: ink)

  box_node(draw, (5.8, 3.65), (11.6, 5.35),
    [*旁路快表（如 TLB）*\ #small[缓存直达槽位；改绑时同步失效]],
    fill_c: accent.lighten(90%), stroke_c: accent)

  box_node(draw, (5.8, 0.45), (11.6, 2.95),
    [*两级晚绑定间接表*\ #small[`h1 -> gpu1_hbm_slot99`（迁移）\ `h3 -> slot_4`（写时复制解耦）]],
    fill_c: soft, stroke_c: ink, w: 0.95pt)

  box_node(draw, (12.7, 3.15), (17.3, 5.35),
    [*热迁移物理槽位*\ #small[`gpu1_hbm_slot99`\ 调用方零代码改动]],
    fill_c: accent.lighten(88%), stroke_c: accent)

  box_node(draw, (12.7, 0.45), (17.3, 2.65),
    [*写时复制新槽位*\ #small[`slot_4`\ 首次写入才分配拷贝]],
    fill_c: white, stroke_c: ink)

  line((4.7, 4.45), (5.8, 4.45), stroke: 0.9pt + accent, mark: arr(accent))
  line((4.7, 3.85), (5.8, 2.25), stroke: 0.85pt + ink, mark: arr(ink))
  line((4.7, 1.45), (5.8, 1.45), stroke: 0.85pt + ink, mark: arr(ink))
  line((11.6, 4.45), (12.7, 4.45), stroke: 0.9pt + accent, mark: arr(accent))
  line((11.6, 2.2), (12.7, 3.8), stroke: 0.85pt + accent, mark: arr(accent))
  line((11.6, 1.3), (12.7, 1.3), stroke: 0.85pt + ink, mark: arr(ink))
})
