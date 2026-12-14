// 第 3 步：四条线程争同一把锁时，五种等待方式的吞吐与公平性。左边越高越好，
// 右边越接近 1 越公平。数据由 ../code/m3.c 测得，每项取三轮中最好的一轮。
#import "common.typ": *
#show: base
#let locks = (
  ([测试\ 并设置], 11.06, 2.81),
  ([先测试再\ 测试并设置], 14.94, 5.53),
  ([加退避], 65.73, 6.98),
  ([排队号], 4.33, 1.00),
  ([链表排队], 3.82, 1.00),
)
#canvas(length: 1cm, {
  import draw: *
  let bar(x0, i, h, col, label) = {
    let bx = x0 + i * 0.95
    rect((bx, 0), (bx + 0.62, h), fill: col.lighten(70%), stroke: 0.8pt + col)
    content((bx + 0.31, h + 0.08), anchor: "south", tiny(label))
    content((bx + 0.31, -0.12), anchor: "north", tiny(locks.at(i).at(0)))
  }
  // 左：吞吐，对数高度
  let H(v) = calc.log(v, base: 10) * 1.55 + 0.6
  content((0, 4.6), anchor: "north-west", small[每秒加解锁次数（百万，纵轴按对数）])
  line((-0.15, 0), (4.85, 0), stroke: 0.8pt + ink)
  for (i, l) in locks.enumerate() {
    bar(0, i, H(l.at(1)), if i == 2 { accent } else { ink }, [#l.at(1)])
  }
  // 右：公平性
  let x1 = 6.6
  content((x1, 4.6), anchor: "north-west", small[同一条线程连续拿到锁的平均次数（1 是完全轮流）])
  line((x1 - 0.15, 0), (x1 + 4.85, 0), stroke: 0.8pt + ink)
  for (i, l) in locks.enumerate() {
    bar(x1, i, l.at(2) * 0.5, if i >= 3 { accent } else { warn }, [#l.at(2)])
  }
  content((0, -0.75), anchor: "north-west", note(11.3)[
    退避把吞吐提到六倍，代价是一条线程平均连占七次锁；两条线程时这个数字甚至到 939。
    排队的两种锁完全轮流，但每次交接都要把锁的那条缓存行搬到下一个核上，吞吐掉到测试并设置锁的四成。])
})
