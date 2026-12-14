// 第 2 步：一条原子指令把“看一眼再占住”合成不可分割的一步；代价是锁变量所在的
// 那条缓存行在各个核之间来回弹。蓝色是这一步新加入的部分，周期数由 ../code/m2.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上：一条原子指令做的事
  content((0, 5.1), anchor: "north-west", small[一条比较并交换指令，在内存系统里不可分割地做完三件事])
  let s = ([读出 `state`], [与期望值 0 比较], [相等就写入 1])
  for i in range(3) {
    unit(draw, (i * 2.7, 4.0), (i * 2.7 + 2.3, 4.6), tiny(s.at(i)), new: true)
    if i < 2 {
      line((i * 2.7 + 2.3, 4.3), ((i + 1) * 2.7, 4.3), stroke: 0.8pt + accent, mark: arrow(accent))
    }
  }
  rect((-0.15, 3.85), (7.55, 4.75), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"),
    radius: 0.12)
  content((7.8, 4.3), anchor: "west", box(width: 3.0cm, tiny[别的核在这中间插不进来]))

  // 下：缓存行在各个核之间弹
  content((0, 3.3), anchor: "north-west", small[争用时锁变量那条缓存行的去向])
  let y = 1.6
  let names = ([核 0\ 持锁], [核 1\ 在自旋], [核 2\ 在自旋], [核 3\ 在自旋])
  for i in range(4) {
    unit(draw, (i * 2.8, y), (i * 2.8 + 1.7, y + 0.85), tiny(names.at(i)), new: i == 0)
  }
  for i in range(3) {
    let a = i * 2.8 + 1.7
    line((a, y + 0.6), (a + 1.1, y + 0.6), stroke: 1pt + warn, mark: arrow(warn))
    line((a + 1.1, y + 0.25), (a, y + 0.25), stroke: 1pt + warn, mark: arrow(warn))
  }
  content((0, y - 0.2), anchor: "north-west", box(width: 11cm,
    text(size: 6pt, fill: warn)[每条线程的每一次重试都要把这条缓存行从别人那里抢过来，并把别人的副本作废]))

  content((0, 0.6), anchor: "north-west", note(11.2)[
    实测无争用时一次加解锁 26 个周期、每秒 8548 万次；两条线程争用时降到每秒 2844 万次，
    四条时 1296 万次。线程加到四倍，吞吐只剩七分之一。])
})
