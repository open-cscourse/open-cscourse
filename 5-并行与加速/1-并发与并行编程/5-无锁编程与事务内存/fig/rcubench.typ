// 第 4 步的实测：读多写少的链表上，四条与八条线程各自完成多少次遍历、多少次更新。
// 蓝色是读-复制-更新，灰色是两种锁；红色标出被宽限期拖垮的写者。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let panel(x0, title, rows, maxv) = {
    content((x0, 3.5), anchor: "west", small(title))
    for (i, r) in rows.enumerate() {
      let (name, v, tag, col) = r
      let y = 2.9 - i * 0.62
      content((x0 - 0.15, y + 0.17), anchor: "east", tiny(name))
      rect((x0, y), (x0 + v / maxv * 2.8, y + 0.34), fill: col.lighten(70%), stroke: 0.4pt + col)
      content((x0 + v / maxv * 2.8 + 0.1, y + 0.17), anchor: "west", tiny(tag))
    }
  }
  panel(2.1, [四条线程，三百毫秒], (
    ([自旋锁], 72, [遍历 72 万次，更新 38 万次], luma(120)),
    ([读写锁], 70, [遍历次数相当，更新只有 0.9 万次], luma(120)),
    ([读-复制-更新], 169, [遍历 169 万次，更新 22 万次], accent),
  ), 169)
  panel(9.4, [八条线程，三百毫秒], (
    ([自旋锁], 52, [遍历 52 万次，更新 5.0 万次], luma(120)),
    ([读-复制-更新], 229, [遍历 229 万次，更新 42 次], warn),
  ), 229)
  content((0.9, 0.9), anchor: "north-west", note(14.0)[
    读者越多，锁版越慢而读-复制-更新越快，因为读者之间根本不互相碰。
    代价全压在写者身上：四条线程时等一个宽限期只要几微秒，
    八条线程挤四个处理器时涨到七八毫秒，三百毫秒里只发出了四十来次更新。])
})
