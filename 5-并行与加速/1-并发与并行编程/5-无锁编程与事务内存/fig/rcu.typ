// 第 4 步：读-复制-更新的四步。蓝色是那一次把整个新版本一起发布出去的写。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let lst(y, label, fresh: false, pub: false, gone: false) = {
    content((-0.15, y + 0.25), anchor: "east", tiny(label))
    for (i, nm) in (([E1], [E2], [E3])).enumerate() {
      let bx = i * 1.5
      unit(draw, (bx, y), (bx + 1.0, y + 0.5), tiny(nm),
        bad: gone and i == 1, bg: if gone and i == 1 { none } else { white }, w: 0.6pt)
      if i > 0 and not pub or (i == 2) {
        line((bx - 0.45, y + 0.25), (bx - 0.02, y + 0.25), stroke: 0.6pt + ink, mark: arrow(ink))
      }
    }
    if fresh {
      unit(draw, (1.5, y - 0.75), (2.5, y - 0.25), tiny[E2′], new: true)
      if pub {
        line((1.0, y + 0.25), (1.45, y - 0.1), stroke: 0.9pt + accent, mark: arrow(accent))
        line((2.5, y - 0.5), (3.3, y + 0.1), stroke: 0.6pt + ink, mark: arrow(ink))
      } else {
        line((2.5, y - 0.5), (3.3, y + 0.1), stroke: 0.6pt + ink, mark: arrow(ink))
      }
    }
  }
  content((0, 4.9), anchor: "west", small[写者改表中的 E2])
  lst(4.1, [原样])
  lst(3.0, [复制一份改好], fresh: true)
  lst(1.4, [一次写发布], fresh: true, pub: true)
  content((4.8, 1.65), anchor: "west", box(width: 3.4cm, tiny(text(fill: accent.darken(20%))[
    这条写之前读者看到的全是旧版本，之后看到的全是新版本])))
  lst(0.3, [等过宽限期再还], gone: true)
  content((4.8, 0.55), anchor: "west", box(width: 3.4cm, tiny[
    所有旧读者都离开之后，E2 才可以被重用]))
  content((0, -0.3), anchor: "north-west", note(11.6)[
    读者不加锁也不写任何共享状态，只顺着指针往下走；写者仍然互相加锁，并且在发布之后多做一件事，
    就是等到所有在发布之前就开始的读者都走完。])
})
