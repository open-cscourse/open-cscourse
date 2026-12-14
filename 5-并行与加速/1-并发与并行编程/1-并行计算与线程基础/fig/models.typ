// 第 6 步：两类并行机器。左边各处理器共用一个地址空间，通信是读写同一个地址；
// 右边各节点只看得见自己的内存，通信要显式地发和收。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.45, 3.6), anchor: "south", small[共享内存：通信是读写同一个地址])
  for (k, x) in ((0, 0.0), (1, 1.3), (2, 2.6), (3, 3.9)) {
    unit(draw, (x, 2.5), (x + 1.0, 3.05), tiny[核 #k])
    line((x + 0.5, 2.5), (x + 0.5, 2.1), stroke: 0.7pt + ink)
  }
  line((0.5, 2.1), (4.4, 2.1), stroke: 0.8pt + ink)
  line((2.45, 2.1), (2.45, 1.85), stroke: 0.7pt + ink, mark: arrow(ink))
  unit(draw, (0.9, 1.25), (4.0, 1.8), small[一个地址空间], new: true)
  content((2.45, 1.15), anchor: "north", tiny[硬件负责让各核看到的内容一致，见 3.3.3])
  // 右边：消息传递
  let bx = 6.0
  content((bx + 2.45, 3.6), anchor: "south", small[消息传递：通信要显式地发和收])
  for (k, x) in ((0, bx + 0.0), (1, bx + 1.65), (2, bx + 3.3)) {
    unit(draw, (x, 2.5), (x + 1.25, 3.05), tiny[节点 #k])
    unit(draw, (x, 1.85), (x + 1.25, 2.4), tiny[自己的内存], new: true)
  }
  for x in (bx + 1.25, bx + 2.9) {
    line((x, 2.75), (x + 0.4, 2.75), stroke: 0.7pt + accent,
      mark: (start: ">", end: ">", fill: accent, scale: 0.5))
  }
  content((bx + 2.45, 1.7), anchor: "north", tiny[发送与接收成对出现，数据越过网络才到对面])
  content((0, 0.85), anchor: "north-west", box(width: 12.5cm, small[
    两类机器只决定通信的代价，不决定能写出什么程序：共享内存的机器上可以用消息传递的写法，
    分布式内存的机器上也可以由软件维护一个共享的地址空间。真正要紧的是哪一种与机器相符，
    因为不相符的那一种要用软件补上硬件没做的事。]))
})
