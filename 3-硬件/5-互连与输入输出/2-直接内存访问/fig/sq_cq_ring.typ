// 3.5.2 图4：生产者消费者双环形队列头尾指针与相位翻转无锁协同
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上层：提交队列 SQ (0 .. 16.4, y 3.05 .. 5.75)
  rect((0, 3.05), (16.4, 5.75), radius: 0.14, fill: accent.lighten(96%), stroke: 0.7pt + accent.lighten(35%))
  content((8.2, 5.42), anchor: "center", small(text(fill: accent)[提交队列 SQ（CPU 攒批填尾并敲 1 次门铃，DMA 引擎顺序取头）]))

  box_node(draw, (0.40, 3.35), (3.10, 4.75), tiny[槽 0\ 已消费], bg: grey, c: ink.lighten(30%))
  box_node(draw, (3.35, 3.35), (6.05, 4.75), tiny[槽 1：`Req 101`\ SGL 描述符], new: true)
  box_node(draw, (6.30, 3.35), (9.00, 4.75), tiny[槽 2：`Req 102`\ SGL 描述符], new: true)
  box_node(draw, (9.25, 3.35), (11.95, 4.75), tiny[槽 3\ 空闲待写], bg: white, c: ink.lighten(30%))

  content((4.70, 5.02), anchor: "center", tiny(text(fill: accent)[`sq_head = 1`]))
  content((10.60, 5.02), anchor: "center", tiny(text(fill: okcol)[`sq_tail = 3`]))

  box_node(draw, (12.35, 3.35), (16.00, 4.75),
    tiny[门铃批处理\ `Doorbell = 3`\ 每核独享无锁],
    bg: white, c: accent)

  // 下层：完成队列 CQ (0 .. 16.4, y 0 .. 2.70)
  rect((0, 0), (16.4, 2.70), radius: 0.14, fill: okcol.lighten(96%), stroke: 0.7pt + okcol.lighten(35%))
  content((8.2, 2.38), anchor: "center", small(text(fill: okcol)[完成队列 CQ（外设回绕翻转相位位，CPU 轮询主存头免清零）]))

  box_node(draw, (0.40, 0.30), (3.10, 1.70), tiny[槽 0：`Req 104`\ `phase = 0` 新项], bg: okcol.lighten(86%), c: okcol)
  box_node(draw, (3.35, 0.30), (6.05, 1.70), tiny[槽 1：上圈残留\ `phase = 1` 旧项], bg: grey, c: ink.lighten(30%))
  box_node(draw, (6.30, 0.30), (9.00, 1.70), tiny[槽 2：上圈残留\ `phase = 1` 旧项], bg: grey, c: ink.lighten(30%))
  box_node(draw, (9.25, 0.30), (11.95, 1.70), tiny[槽 3：上圈残留\ `phase = 1` 旧项], bg: grey, c: ink.lighten(30%))

  content((1.75, 1.98), anchor: "center", tiny(text(fill: okcol)[`cq_head = 0`]))
  content((4.70, 1.98), anchor: "center", tiny(text(fill: accent)[`cq_tail = 1`]))

  box_node(draw, (12.35, 0.30), (16.00, 1.70),
    tiny[越过槽 0 回绕时\ 相位由 1 翻 0\ 零 MMIO 读],
    bg: white, c: okcol)
})
