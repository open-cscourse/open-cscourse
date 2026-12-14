// 第 1 步：比较并交换的重试循环。蓝色是这一次成功换上去的栈顶，红色是因为别人抢先改过而失败的那一次。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let stack(x, y, top, nodes, mark: none) = {
    unit(draw, (x, y), (x + 1.0, y + 0.5), tiny(top), new: mark == "new", bad: mark == "bad")
    for i in range(nodes.len()) {
      let bx = x + 1.5 + i * 0.95
      unit(draw, (bx, y), (bx + 0.75, y + 0.5), tiny(nodes.at(i)), bg: white, w: 0.6pt)
      if i > 0 { line((bx - 0.2, y + 0.25), (bx - 0.02, y + 0.25), stroke: 0.6pt + ink, mark: arrow(ink)) }
    }
    line((x + 1.0, y + 0.25), (x + 1.45, y + 0.25), stroke: 0.7pt + ink, mark: arrow(ink))
  }
  // 成功的一次压栈
  content((0, 3.5), anchor: "west", small[压栈：读出栈顶，把新结点接到它前面，再用一条指令把栈顶换掉])
  stack(0, 2.7, [栈顶], ([A], [B]))
  unit(draw, (4.4, 2.7), (5.15, 3.2), tiny[N], new: true)
  line((5.15, 2.95), (4.1, 2.95), stroke: 0.8pt + accent, mark: arrow(accent))
  content((5.5, 2.95), anchor: "west", tiny[比较并交换（栈顶，A，N）成功])
  stack(0, 1.8, [栈顶], ([N], [A], [B]), mark: "new")

  // 失败的一次
  content((0, 1.1), anchor: "west", small[别人抢先改过栈顶时，比较并交换失败，整件事从头再来])
  stack(0, 0.3, [栈顶], ([X], [A]), mark: "bad")
  content((5.5, 0.55), anchor: "west", tiny(text(fill: warn)[栈顶已经不是 A，比较并交换返回失败]))
  content((5.5, 0.1), anchor: "west", tiny[重新读出栈顶，重新接线，再试一次])
  content((0, -0.4), anchor: "north-west", note(13.8)[
    重试循环保证的是整体有进展：失败的那条线程之所以失败，是因为另一条线程刚刚成功。
    它不保证每条线程都有进展，所以一条倒霉的线程可以一直失败下去。])
})
