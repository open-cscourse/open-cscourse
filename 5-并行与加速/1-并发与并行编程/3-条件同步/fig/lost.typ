// 第 2 步：把检查与等待拆成两段之后丢掉的那次唤醒。红色是出错的地方：
// 通知在等待方还没睡下的那道缝里发出，没有人收，于是凭空消失。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  axis(draw, 0.6, 10.2, 0.25, [时间])
  content((0.5, 2.25), anchor: "east", small[等待方])
  unit(draw, (0.6, 2.0), (2.0, 2.5), tiny[取锁、查条件])
  unit(draw, (2.0, 2.0), (2.7, 2.5), tiny[放锁])
  rect((2.7, 2.0), (5.6, 2.5), radius: 0.1,
    stroke: (paint: warn, thickness: 1pt, dash: "dashed"), fill: warn.lighten(94%))
  content((4.15, 2.25), tiny(text(fill: warn)[缝：锁已放掉，等待还没开始]))
  unit(draw, (5.6, 2.0), (6.4, 2.5), tiny[取锁])
  unit(draw, (6.4, 2.0), (9.6, 2.5), tiny[`cond_wait`：等下一次通知],
    stroke-paint: warn, bg: warn.lighten(90%))
  content((0.5, 0.95), anchor: "east", small[通知方])
  unit(draw, (3.1, 0.7), (4.4, 1.2), tiny[取锁、改状态])
  unit(draw, (4.4, 0.7), (5.2, 1.2), tiny[`signal`])
  line((4.8, 1.2), (4.8, 1.95),
    stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"), mark: arrow(warn))
  content((5.35, 1.5), anchor: "west", tiny(text(fill: warn)[等待队列是空的，这次通知丢了]))
  content((8.2, 1.2), anchor: "north", tiny(text(fill: warn)[它永远醒不过来]))
  content((0.0, 3.1), anchor: "west", small[
    修法是从检查条件到进入等待一直握着锁，把放锁交给 `pthread_cond_wait` 去做。])
})
