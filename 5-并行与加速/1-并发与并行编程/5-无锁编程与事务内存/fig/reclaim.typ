// 第 3 步：两种安全内存回收。左边按时代，右边按危险指针；蓝色是读者自己要写的那一格。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：基于时代的回收
  content((0, 3.6), anchor: "west", small[基于时代的回收])
  unit(draw, (0, 2.9), (2.0, 3.4), tiny[全局时代 e])
  for i in range(3) {
    unit(draw, (0, 2.1 - i * 0.6), (2.0, 2.5 - i * 0.6),
      tiny[读者 #i 宣告 #(if i == 1 { [e−2] } else { [e] })], new: true, w: 0.7pt)
  }
  unit(draw, (2.6, 1.5), (5.4, 3.4), [])
  content((4.0, 3.15), tiny[待还的结点])
  for i in range(3) {
    content((4.0, 2.75 - i * 0.4), tiny[结点，记着时代 #(("e", "e−1", "e−3").at(i))])
  }
  line((2.0, 1.9), (2.55, 2.4), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.6, 1.3), anchor: "north-west", note(3.6)[
    最小的宣告值是 e−2，只有记着 e−3 的那个能还。])

  // 右：危险指针
  let x0 = 7.2
  content((x0, 3.6), anchor: "west", small[危险指针])
  for i in range(3) {
    unit(draw, (x0, 2.9 - i * 0.6), (x0 + 2.0, 3.3 - i * 0.6),
      tiny[读者 #i 指着 #(("N7", "—", "N3").at(i))], new: true, w: 0.7pt)
  }
  unit(draw, (x0 + 2.6, 1.5), (x0 + 5.0, 3.3), [])
  content((x0 + 3.8, 3.05), tiny[待还的结点])
  for i in range(3) {
    content((x0 + 3.8, 2.65 - i * 0.4), tiny(if i == 0 { [N7，被钉住] } else { [N#(4 - i)，可以还] }))
  }
  line((x0 + 2.0, 1.9), (x0 + 2.55, 2.4), stroke: 0.8pt + accent, mark: arrow(accent))
  content((x0 + 2.6, 1.3), anchor: "north-west", note(3.1)[
    回收时逐个对照各线程的那一格。])
  content((0, 0.9), anchor: "north-west", note(13.6)[
    本机四条线程、三百毫秒：时代回收每秒 9.6 兆次操作，但待还队列会攒满 1024 个结点；
    危险指针只钉住真正被指着的 2 个结点，吞吐却掉到每秒 6.2 兆次。
    一个在临界区里卡住二百微秒的读者把时代回收的写者挡住了 56 次，对危险指针一次也没挡住。])
})
