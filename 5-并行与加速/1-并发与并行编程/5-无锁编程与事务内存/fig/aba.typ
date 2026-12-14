// 第 2 步：ABA。T0 读到的栈顶指针在它发出比较并交换时又变回了 A，指令因此成功，而链表已经坏了。
// 红色是出错的那一步，灰色是 T0 被抢占、什么也没做的那一段。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let sx = 4.3
  let stack(y, nodes, bad: false) = {
    for i in range(nodes.len()) {
      let bx = sx + i * 0.95
      unit(draw, (bx, y), (bx + 0.75, y + 0.45), tiny(nodes.at(i)),
        bad: bad and i == 0, bg: if bad and i == 0 { none } else { white }, w: 0.6pt)
      if i > 0 {
        line((bx - 0.2, y + 0.22), (bx - 0.02, y + 0.22), stroke: 0.6pt + ink, mark: arrow(ink))
      }
    }
    content((sx - 0.2, y + 0.22), anchor: "east", tiny[栈顶])
  }
  let step(y, left, right, nodes, bad: false) = {
    if left != none { content((4.0, y + 0.22), anchor: "east", tiny(left)) }
    if right != none { content((sx + 3.1, y + 0.22), anchor: "west", tiny(right)) }
    stack(y, nodes, bad: bad)
  }
  content((0, 4.4), anchor: "west", small[线程 T0])
  content((sx + 3.1, 4.4), anchor: "west", small[线程 T1])
  // 左侧 T0 的说明放在 x < 4.0 的区域
  content((4.0, 3.75), anchor: "east", tiny[读出栈顶 A，算出后继 B])
  stack(3.6, ([A], [B], [C]))
  content((4.0, 3.0), anchor: "east", tiny(text(fill: luma(110))[被抢占，还没发出比较并交换]))
  content((sx + 3.1, 3.0), anchor: "west", tiny[弹出 A，再弹出 B])
  stack(2.85, ([C],))
  content((sx + 3.1, 2.3), anchor: "west", tiny[把 A 压回去（或者让分配器把 A 的地址再发一次）])
  stack(2.1, ([A], [C]))
  content((4.0, 1.4), anchor: "east",
    tiny(text(fill: warn)[比较并交换（栈顶，A，B）：栈顶确实是 A，于是成功]))
  stack(1.35, ([B], [C]), bad: true)
  content((sx + 3.1, 1.35), anchor: "west", tiny(text(fill: warn)[A 丢了，B 回到了栈里]))
  content((0, 0.8), anchor: "north-west", note(13.5)[
    比较并交换只认那 8 个字节的值，认不出这期间栈被动过。本机用两条线程在三个结点上按这个时序对一次，
    两种造法都百分之百复现：把 A 还给分配器再要回同一个地址是一种，根本不释放、只是把同一个 A 压回去是另一种。
    所以延迟回收只堵住了前一种。])
})
