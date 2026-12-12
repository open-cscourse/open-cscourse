// 同一个 w[i][j]，二维数组把行首地址算出来，指针数组把它读出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rw = 2.6      // 一行的画宽
  // 左边：二维数组，四行连续
  content((0, 4.9), anchor: "west", small[`const int w[4][8]`，四行必须连着放])
  for i in range(4) {
    let y = 4.1 - i * 0.55
    rect((1.5, y), (1.5 + rw, y + 0.5), radius: 0.05, stroke: 0.7pt + ink, fill: grey)
    content((1.5 + rw / 2, y + 0.25), align(center, small[第 #i 行，32 字节]))
    content((1.4, y + 0.25), anchor: "east", mono("+" + str(i * 32)))
  }
  content((0, 1.6), anchor: "north-west", box(width: 4.6cm, small[
    行首地址由加法算出来，每换一行加 32。四行之间不许有空隙，
    行长写在类型里，编译期就知道。]))

  // 右边：指针数组，四个指针指向任意位置
  content((6.2, 4.9), anchor: "west", small[`const int *w[4]`，四个指针，行在哪里都行])
  for i in range(4) {
    let y = 4.1 - i * 0.55
    rect((6.2, y), (7.3, y + 0.5), radius: 0.05, stroke: 0.7pt + accent,
      fill: accent.lighten(88%))
    content((6.75, y + 0.25), align(center, small[指针 #i]))
  }
  let dst = (3.55, 2.45, 1.35, 0.25)   // 四行落在右边的任意高度
  for i in range(4) {
    let y = 4.1 - i * 0.55
    let ty = dst.at(i)
    rect((9.6, ty), (9.6 + rw, ty + 0.5), radius: 0.05, stroke: 0.7pt + ink, fill: grey)
    content((9.6 + rw / 2, ty + 0.25), align(center, small[第 #i 行]))
    line((7.35, y + 0.25), (9.55, ty + 0.25), mark: arrow(accent), stroke: 0.7pt + accent)
  }
  content((6.2, 1.6), anchor: "north-west", box(width: 3.1cm, small[
    行首地址要先从指针数组里读出来，每行多一次访存。]))
})
