// 第 2 步：每条线程一个双端队列，自己从队尾取、偷别人时从队头取。
// 蓝色是这一步新加的分布式队列与窃取通路。数字由 ../code/t2.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let qx = (0.4, 3.5, 6.6, 9.7)
  let fill_n = (0, 2, 4, 1)
  for i in range(4) {
    let x = qx.at(i)
    rect((x, 1.3), (x + 1.5, 4.1), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
    content((x + 0.75, 4.22), anchor: "south", tiny[线程 #i 的队列])
    for j in range(fill_n.at(i)) {
      rect((x + 0.18, 1.5 + j * 0.62), (x + 1.32, 1.5 + j * 0.62 + 0.48), radius: 0.06,
        stroke: 0.5pt + ink, fill: white)
      content((x + 0.75, 1.74 + j * 0.62), tiny[任务])
    }
    unit(draw, (x, 0.45), (x + 1.5, 1.05), tiny[线程 #i])
  }
  // 队头与队尾
  content((qx.at(2) + 1.62, 3.85), anchor: "west", tiny(text(fill: accent)[小偷从队头这一端取]))
  content((qx.at(2) + 1.62, 1.72), anchor: "west", tiny(text(fill: accent)[主人从队尾这一端取]))
  line((qx.at(2) + 1.55, 3.8), (qx.at(2) + 1.35, 3.8), stroke: 0.7pt + accent,
    mark: arrow(accent))
  line((qx.at(2) + 1.55, 1.74), (qx.at(2) + 1.35, 1.74), stroke: 0.7pt + accent,
    mark: arrow(accent))
  // 自己取
  line((qx.at(2) + 0.75, 1.5), (qx.at(2) + 0.75, 1.05), stroke: 0.9pt + ink, mark: arrow(ink))
  // 偷
  line((qx.at(0) + 0.75, 0.75), (qx.at(2) + 0.1, 3.75), stroke: (paint: warn, thickness: 1pt,
    dash: "dashed"), mark: arrow(warn))
  content((qx.at(1) + 0.3, 2.6), anchor: "west", tiny(text(fill: warn)[没活了就随机挑一个受害者，从它的队头偷一个]))
  content((0, 0.1), anchor: "north-west", box(width: 13.5cm, small[
    主人在队尾推入和取出，小偷在队头取出，两端各自落在队列的两头，
    平常谁也碰不到谁，因此一次取任务的代价不随线程数上升。
    512 个任务里只发生了 93 次窃取，这个数本身就是负载不均的度量：
    负载越匀，偷得越少。]))
})
