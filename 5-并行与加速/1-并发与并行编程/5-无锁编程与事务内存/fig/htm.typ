// 第 5 步：硬件事务内存怎么实现。缓存行上多出读集合与写集合两个标记位，
// 一致性协议送来的请求撞上它们就整段回滚。蓝色是为事务加上去的东西。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 缓存行的格式
  content((0, 3.4), anchor: "west", small[缓存行多出两位])
  unit(draw, (0, 2.6), (1.3, 3.1), tiny[MESI 态])
  unit(draw, (1.3, 2.6), (1.9, 3.1), tiny[R], new: true)
  unit(draw, (1.9, 2.6), (2.5, 3.1), tiny[W], new: true)
  unit(draw, (2.5, 2.6), (3.5, 3.1), tiny[标记])
  unit(draw, (3.5, 2.6), (6.0, 3.1), tiny[64 字节数据])
  content((0, 2.3), anchor: "north-west", note(6.2)[
    事务里读过的行置 R，写过的行置 W；提交或回滚时这些位一起清掉。
    别人要读一条 W 的行，或者要独占一条 R 的行，就是一次冲突。])

  // 本机实测
  let x0 = 7.0
  content((x0, 3.4), anchor: "west", small[本机实测（四条线程，三百毫秒）])
  let bar(y, name, v, maxv, col, tag) = {
    content((x0 - 0.15, y + 0.17), anchor: "east", tiny(name))
    rect((x0, y), (x0 + v / maxv * 3.0, y + 0.34), fill: col.lighten(70%), stroke: 0.4pt + col)
    content((x0 + v / maxv * 3.0 + 0.1, y + 0.17), anchor: "west", tiny(tag))
  }
  bar(2.65, [临界区不相交，用锁], 11.91, 68.0, warn, [每秒 11.9 兆次])
  bar(2.15, [临界区不相交，用事务], 67.88, 68.0, accent, [每秒 67.9 兆次，提交率 99.9%])
  bar(1.45, [都改同一个数，用锁], 12.61, 68.0, accent, [每秒 12.6 兆次])
  bar(0.95, [都改同一个数，用事务], 5.65, 68.0, warn, [每秒 5.7 兆次，提交率 17.9%])
  content((x0, 0.6), anchor: "north-west", note(7.4)[
    一个事务里写两三百条缓存行还能稳稳提交，写到三百到五百条之间就再也提交不了，
    与本机 32 KiB 的一级数据缓存对得上；碰到还没有映射进来的页，事务一次也提交不了。])
})
