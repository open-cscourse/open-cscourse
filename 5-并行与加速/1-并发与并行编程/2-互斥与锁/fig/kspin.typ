// 第 4 步补充：内核自旋锁是关中断加自旋。蓝色是关中断这一步，红色是不关中断时
// 中断处理程序要同一把锁造成的自锁。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.3), anchor: "north-west", small[不关中断])
  unit(draw, (0, 3.3), (2.3, 3.9), tiny[线程持有锁])
  unit(draw, (2.9, 3.3), (5.4, 3.9), tiny[中断打断了它], bad: true)
  unit(draw, (6.0, 3.3), (8.8, 3.9), tiny[处理程序要同一把锁], bad: true)
  line((2.3, 3.6), (2.9, 3.6), stroke: 0.9pt + ink, mark: arrow(ink))
  line((5.4, 3.6), (6.0, 3.6), stroke: 0.9pt + warn, mark: arrow(warn))
  content((9.0, 3.6), anchor: "west", box(width: 3.2cm, tiny(text(fill: warn)[等一个永远不会解锁的自己])))

  content((0, 2.9), anchor: "north-west", small[关中断加自旋])
  let steps = ([关本核中断], [自旋抢锁], [临界区], [放锁], [恢复中断])
  for i in range(5) {
    unit(draw, (i * 2.0, 1.4), (i * 2.0 + 1.7, 2.0), tiny(steps.at(i)),
      new: i == 0 or i == 4)
    if i < 4 { line((i * 2.0 + 1.7, 1.7), ((i + 1) * 2.0, 1.7), stroke: 0.8pt + ink, mark: arrow(ink)) }
  }
  content((0, 1.1), anchor: "north-west", note(11.5)[
    嵌套时不能在放掉里层锁时顺手开中断，所以中断状态记在每个核上，
    用一个计数器记有多少层关中断还没退，退到最外层才恢复。
    由此得到自旋锁的纪律：临界区要短，持锁期间绝不让出处理器。])
})
