// 第 4 步：两条线程每一轮先各自举旗，再同时去看对方。上面一条是对称的情形，
// 两边每一轮都看见对方举着旗子于是一起放下，二十万次尝试一次也没进去；
// 下面一条让谦让之后随机跳过几轮，对称一被打破就有人走得动。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 0.92
  let cell(x, y, body, col) = box_(draw, (x, y - 0.22), (x + w - 0.1, y + 0.22),
    text(size: 5.5pt, body), col: col)
  // 对称的八轮：两边一直在举旗与放下之间同步地来回
  let y1 = 3.1
  content((-0.15, y1 + 0.3), anchor: "east", small[T0])
  content((-0.15, y1 - 0.3), anchor: "east", small[T1])
  content((-0.15, y1 + 1.0), anchor: "east", small[互相谦让])
  for i in range(8) {
    cell(i * w, y1 + 0.3, [举旗], warn)
    cell(i * w, y1 - 0.3, [举旗], warn)
    content((i * w + (w - 0.1) / 2, y1 + 0.62), anchor: "south", text(size: 5pt)[#(i + 1)])
  }
  content((8 * w + 0.15, y1), anchor: "west", text(size: 6pt, fill: warn)[
    两边都看见对方举着旗子，\
    于是都放下重来：二十万次\
    尝试，进展恰好是零。])
  // 打破对称之后：谁跳过了这一轮，另一个就走得动
  let y2 = 1.1
  let a = ("举旗", "举旗", "跳过", "举旗", "举旗", "跳过", "跳过", "举旗")
  let b = ("举旗", "举旗", "举旗", "举旗", "跳过", "举旗", "跳过", "举旗")
  content((-0.15, y2 + 0.3), anchor: "east", small[T0])
  content((-0.15, y2 - 0.3), anchor: "east", small[T1])
  content((-0.15, y2 + 1.0), anchor: "east", small[随机跳过几轮])
  for i in range(8) {
    let pass = a.at(i) != b.at(i)
    cell(i * w, y2 + 0.3, [#a.at(i)], if pass and a.at(i) == "举旗" { good } else { ink })
    cell(i * w, y2 - 0.3, [#b.at(i)], if pass and b.at(i) == "举旗" { good } else { ink })
    content((i * w + (w - 0.1) / 2, y2 + 0.62), anchor: "south", text(size: 5pt)[#(i + 1)])
  }
  content((8 * w + 0.15, y2), anchor: "west", text(size: 6pt, fill: good)[
    只要有一边跳过，另一边\
    就进得去：四十万次尝试\
    完成了约八万次。])
  content((-1.5, 0.3), anchor: "north-west", small[
    活锁与死锁的区别全在这里：两条线程一直在运行、一直在改变状态，处理器也是满的，\
    可是完成的工作是零。消除它靠的不是加锁，\
    而是不让两边的重试永远对齐。])
})
