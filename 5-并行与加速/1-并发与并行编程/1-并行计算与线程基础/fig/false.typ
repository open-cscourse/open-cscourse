// 第 4 步：伪共享。两条线程各自更新自己的那个计数器，距离小于一个缓存行时它们落在同一行里，
// 那一行就要在两个核之间来回搬；距离到了 64 字节，两个计数器各占一行，互不相干。
// 数字由 ../code/p4.c 测得，一致性协议本身见 3.3.3。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上：同一行
  content((-0.15, 3.55), anchor: "east", small[相隔 8 字节])
  for k in range(8) {
    unit(draw, (k * 0.46, 3.3), (k * 0.46 + 0.44, 3.8), tiny[], new: k < 2,
      bg: if k == 0 { warn.lighten(80%) } else if k == 1 { accent.lighten(70%) } else { grey })
  }
  content((0.22, 3.55), tiny[a])
  content((0.68, 3.55), tiny[b])
  line((0, 3.95), (3.66, 3.95), stroke: 0.7pt + ink,
    mark: (start: ">", end: ">", fill: ink, scale: 0.5))
  content((1.83, 4.0), anchor: "south", tiny[一个 64 字节的缓存行])
  content((3.9, 3.55), anchor: "west", small[两个核轮流把这一行抢过去])
  // 下：相隔一行
  content((-0.15, 2.3), anchor: "east", small[相隔 64 字节])
  for k in range(8) {
    unit(draw, (k * 0.46, 2.05), (k * 0.46 + 0.44, 2.55), tiny[],
      bg: if k == 0 { warn.lighten(80%) } else { grey })
  }
  content((0.22, 2.3), tiny[a])
  for k in range(2) {
    unit(draw, (3.68 + k * 0.46, 2.05), (3.68 + k * 0.46 + 0.44, 2.55), tiny[],
      bg: if k == 0 { accent.lighten(70%) } else { grey })
  }
  content((3.90, 2.3), tiny[b])
  line((3.66, 1.95), (3.66, 2.65), stroke: 1pt + accent)
  content((3.66, 2.7), anchor: "south", tiny[行的边界])
  content((4.7, 2.3), anchor: "west", small[各占一行，谁也不打扰谁])
  // 实测的柱子
  let bx = 0.3
  content((bx - 0.45, 1.22), anchor: "east", small[普通的读改写])
  let bar(y, v, col, lab) = {
    rect((bx, y), (bx + v * 0.26, y + 0.38), fill: col, stroke: 0.4pt + ink)
    content((bx + v * 0.26 + 0.1, y + 0.19), anchor: "west", tiny(lab))
  }
  bar(1.25, 3.1, warn.lighten(70%), [同一行内每次 3.1 纳秒])
  bar(0.8, 2.1, accent.lighten(70%), [相隔一行每次 2.1 纳秒，慢 1.5 倍])
  content((bx - 0.45, 0.32), anchor: "east", small[原子的读改写])
  bar(0.35, 32.0 / 4, warn.lighten(40%), [同一行内每次三十纳秒上下])
  bar(-0.1, 7.0 / 4, accent.lighten(40%), [相隔一行每次 7 纳秒，差四五倍。这两根柱子的横轴压缩了 4 倍])
  content((bx - 1.3, -0.5), anchor: "north-west", box(width: 13cm, small[
    两条线程一个数据也没共享，却被硬件当成共享的，因为一致性的单位是缓存行而不是变量。
    普通的读改写只慢一半，是因为一个核抢到这一行之后能连着做几十次才被抢走；
    原子的读改写每一次都必须独占这一行，于是每一次都要付一趟搬运的钱。]))
})
