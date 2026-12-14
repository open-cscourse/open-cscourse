// 第 2 步：四个必要条件各对应一种修法，每一种都做成了能跑的版本。
// 右边是实测吞吐，取自 ../code/b2.c 的五次运行的中位数，单位是每秒完成的转账笔数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([原样不改], [两条线程各按各的方向取锁], 0.0, warn, [两把锁都举着，卡住]),
    ([循环等待], [总是先锁编号小的那个账户], 5.0, accent, [500 万笔每秒]),
    ([持有并等待], [在一把大门锁的保护下一次申请两把], 1.9, accent, [194 万笔每秒]),
    ([不可抢占], [第二把改用尝试加锁，失败就放掉第一把], 11.2, accent, [1120 万笔每秒]),
    ([互斥], [余额改成原子变量，不再需要独占], 13.5, accent, [1350 万笔每秒]),
  )
  let y0 = 4.0
  content((1.0, y0 + 0.75), anchor: "south", small[被拿掉的条件])
  content((5.3, y0 + 0.75), anchor: "south", small[这一版怎么做])
  content((10.6, y0 + 0.75), anchor: "south", small[实测吞吐])
  for (i, r) in rows.enumerate() {
    let (cond, how, rate, col, note) = r
    let y = y0 - i * 0.78
    box_(draw, (0.0, y - 0.26), (2.0, y + 0.26), tiny(cond), col: col)
    box_(draw, (2.3, y - 0.26), (8.3, y + 0.26), tiny(how), col: col)
    if rate > 0 { bar(draw, 8.7, y - 0.18, rate / 13.5 * 2.0, 0.36, col, note) }
    else { content((8.7, y), anchor: "west", text(size: 6pt, fill: warn, note)) }
  }
  content((0.0, y0 - 5 * 0.78 - 0.1), anchor: "north-west", small[
    四种修法都让 40 万笔转账跑完而且账面是平的。定序取锁最简单，却让两条线程每一轮\
    都先抢同一把锁；一次申请全部多走一道大门，慢了一倍半；改成可共享最快，代价是\
    “两个账户之间的一次转账”不再是一个不可分割的动作。])
})
