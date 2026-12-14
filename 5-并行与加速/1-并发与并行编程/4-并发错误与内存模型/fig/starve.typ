// 第 4 步：四条线程抢一把测试置位自旋锁一秒钟，每拿到一次就数一数在这之前它眼看着
// 锁被交给别人多少次。横轴按 2 的幂分档，纵轴是对数刻度。数据取自 ../code/b4.c 的
// 一次运行：一秒内共交出 4635994 次，四条线程分别拿到 99.8 万、170.0 万、86.7 万、107.1 万次。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let data = (3694157, 487153, 245561, 81327, 49497, 41102, 24568, 9379, 2326, 493,
    145, 52, 41, 23, 53, 55, 32, 15, 12, 3)
  let w = 0.46
  let h(v) = calc.log(v) * 0.58
  let y0 = 0.0
  for (i, v) in data.enumerate() {
    let x = 0.6 + i * w
    rect((x, y0), (x + w - 0.08, y0 + h(v)),
      stroke: 0.5pt + (if i < 2 { accent } else { warn }),
      fill: (if i < 2 { accent } else { warn }).lighten(72%))
  }
  line((0.6, y0), (0.6 + 20 * w, y0), stroke: 0.7pt + ink)
  for (i, t) in ((0, [0]), (5, [16]), (10, [512]), (15, [16384]), (19, [26 万])) {
    content((0.6 + i * w + (w - 0.08) / 2, y0 - 0.1), anchor: "north", tiny(t))
  }
  content((0.6 + 10 * w, y0 - 0.5), anchor: "north", small[
    这一次拿到锁之前，锁被交给别人的次数])
  line((0.5, y0), (0.5, y0 + h(4000000)), stroke: 0.7pt + ink)
  for p in range(7) {
    let v = calc.pow(10, p)
    line((0.45, h(v)), (0.5, h(v)), stroke: 0.6pt + ink)
    content((0.42, h(v)), anchor: "east", tiny[#if p == 0 [1] else [10#super[#p]]])
  }
  content((0.0, y0 + h(4000000) + 0.15), anchor: "west", small[次数（对数刻度）])
  content((0.6 + 4.3 * w, h(3694157) - 0.1), anchor: "west", text(size: 6pt, fill: accent)[
    八成的加锁是同一条线程刚放掉又立刻抢回去])
  content((0.6 + 13 * w, h(60000)), anchor: "west", text(size: 6pt, fill: warn)[
    尾巴一直拖到 35 万：\
    有线程眼看着锁被交出去\
    三十多万次才轮到自己])
  content((-0.5, y0 - 1.0), anchor: "north-west", small[
    四条线程一秒内拿到锁的总次数相差只有两倍，看平均值像是公平的；真正难受的是尾部，\
    而尾部正是一个请求最坏要等多久。测试置位锁不记录谁先来，谁的缓存里还留着那行就谁赢。])
})
