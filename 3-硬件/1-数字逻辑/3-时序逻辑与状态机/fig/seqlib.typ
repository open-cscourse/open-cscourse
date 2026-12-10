// 本小节的图共用的部件，建立在 3.1.1 的 lib.typ 之上。
#import "lib.typ": *

// 在 o 处画交叉耦合的或非门 SR 锁存器。上面的门接 r，下面的门接 s。
// r 引脚在 (ox, oy + 1.8)，s 引脚在 (ox, oy - 1.8)，输出 q 在 (ox + 3.0, oy + 1.5)，q 的反相在 (ox + 3.0, oy - 1.5)。
#let srlatch(o, col, labels: true) = {
  let (ox, oy) = o
  gate("nor", (ox, oy + 1.5), col: col)
  gate("nor", (ox, oy - 1.5), col: col)
  wire(col, (ox + 1.3, oy + 1.5), (ox + 3.0, oy + 1.5))
  wire(col, (ox + 1.3, oy - 1.5), (ox + 3.0, oy - 1.5))
  dot((ox + 2.2, oy + 1.5), col); dot((ox + 1.7, oy - 1.5), col)
  wire(col, (ox + 2.2, oy + 1.5), (ox + 2.2, oy + 0.5), (ox - 1.0, oy + 0.5), (ox - 1.0, oy - 1.2), (ox, oy - 1.2))
  wire(col, (ox + 1.7, oy - 1.5), (ox + 1.7, oy - 0.5), (ox - 1.5, oy - 0.5), (ox - 1.5, oy + 1.2), (ox, oy + 1.2))
  if labels {
    lab((ox + 3.1, oy + 1.5), [$Q$], col: col)
    lab((ox + 3.1, oy - 1.5), [$overline(Q)$], col: col)
  }
}

// 带箭头的连线，箭头在最后一点上。
#let awire(col, ..pts) = draw.line(..pts, stroke: 1.1pt + col, mark: (end: ">", fill: col, scale: 0.6))
