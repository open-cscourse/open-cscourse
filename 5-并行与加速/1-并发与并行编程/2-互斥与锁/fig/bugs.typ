// 第 5 步：三种用错锁的后果，画成“谁在等谁”的图。红色的箭头连成一个环就是死锁。
// 三种情形的返回值由 ../code/m5.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let title(x, t) = content((x, 3.5), anchor: "north-west", small(t))
  // 忘记解锁
  title(0, [忘记解锁])
  unit(draw, (0, 2.3), (1.5, 2.9), tiny[线程 1])
  unit(draw, (0, 1.2), (1.5, 1.8), tiny[锁], new: true)
  unit(draw, (2.3, 2.3), (3.8, 2.9), tiny[线程 2])
  line((0.75, 2.3), (0.75, 1.8), stroke: 0.9pt + accent, mark: arrow(accent))
  content((0.85, 2.05), anchor: "west", tiny[拿了就走])
  line((3.05, 2.3), (1.5, 1.6), stroke: 0.9pt + warn, mark: arrow(warn))
  content((3.9, 1.6), anchor: "west", tiny(text(fill: warn)[永远等下去]))
  content((0, 0.9), anchor: "north-west", tiny[
    实测后来的线程超时返回 `ETIMEDOUT`。])

  // 重复加锁
  title(5.4, [同一把锁加两次])
  unit(draw, (5.4, 2.3), (6.9, 2.9), tiny[线程 1])
  unit(draw, (5.4, 1.2), (6.9, 1.8), tiny[锁], new: true)
  line((6.0, 2.3), (6.0, 1.8), stroke: 0.9pt + accent, mark: arrow(accent))
  line((6.6, 1.8), (6.6, 2.3), stroke: 0.9pt + warn, mark: arrow(warn))
  content((7.1, 2.05), anchor: "west", tiny[自己等自己])
  content((5.4, 0.9), anchor: "north-west", tiny[
    普通锁卡死，检错锁返回 `EDEADLK`，\ 可重入锁放行但要解两次。])

  // 反序取两把锁
  title(10.4, [两把锁次序相反])
  unit(draw, (10.4, 2.5), (11.9, 3.1), tiny[线程 1])
  unit(draw, (13.0, 2.5), (14.5, 3.1), tiny[线程 2])
  unit(draw, (10.4, 1.3), (11.9, 1.9), tiny[锁 A], new: true)
  unit(draw, (13.0, 1.3), (14.5, 1.9), tiny[锁 B], new: true)
  line((11.15, 2.5), (11.15, 1.9), stroke: 0.9pt + accent, mark: arrow(accent))
  line((13.75, 2.5), (13.75, 1.9), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.9, 2.35), (13.0, 1.75), stroke: 0.9pt + warn, mark: arrow(warn))
  line((13.0, 2.0), (11.9, 1.5), stroke: 0.9pt + warn, mark: arrow(warn))
  content((10.4, 1.0), anchor: "north-west", tiny[
    两条红箭头连成一个环，两条线程都停住。\ 测试里把它放在子进程中并限时一秒。])
})
