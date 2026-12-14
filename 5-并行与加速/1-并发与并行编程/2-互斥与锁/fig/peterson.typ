// 第 1 步：皮特森算法的协议，以及它在本机上失效的那条路径。蓝色是协议本身，
// 红色是写进存储缓冲却还没被对方看见的那两次写。失效次数由 ../code/m1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：协议
  content((0, 5.0), anchor: "north-west", small[线程 i 的协议，对手是 j])
  let proto = (
    [`flag[i] = 1;`], [举起自己的旗子],
    [`turn = j;`], [把对方的名字贴在门上],
    [`while (flag[j] && turn == j);`], [对方不举旗或者门上是自己的名字就进去],
    [`flag[i] = 0;`], [出来时放下旗子],
  )
  for i in range(4) {
    let y = 4.1 - i * 1.05
    unit(draw, (0, y), (5.0, y + 0.55), tiny(proto.at(i * 2)), new: true)
    content((0.1, y - 0.08), anchor: "north-west", tiny(proto.at(i * 2 + 1)))
  }

  // 右：存储缓冲让两边都看不见对方的旗子
  let col = (6.0, 9.4)
  content((6.0, 5.0), anchor: "north-west", small[本机上会走到的一条路径])
  content((col.at(0) + 1.55, 4.25), anchor: "south", tiny[核 0 上的线程 0])
  content((col.at(1) + 1.55, 4.25), anchor: "south", tiny[核 1 上的线程 1])
  unit(draw, (col.at(0), 3.55), (col.at(0) + 3.1, 4.15), tiny[写 `flag[0]=1`，停在存储缓冲里], bad: true)
  unit(draw, (col.at(1), 3.55), (col.at(1) + 3.1, 4.15), tiny[写 `flag[1]=1`，停在存储缓冲里], bad: true)
  unit(draw, (col.at(0), 2.75), (col.at(0) + 3.1, 3.35), tiny[读 `flag[1]`，读到的还是 0], new: true)
  unit(draw, (col.at(1), 2.75), (col.at(1) + 3.1, 3.35), tiny[读 `flag[0]`，读到的还是 0], new: true)
  content((6.0, 2.55), anchor: "north-west", box(width: 6.5cm,
    text(size: 6pt, fill: warn)[两次写都还没离开各自的存储缓冲，两次读于是都看见对方没有举旗]))
  line((9.3, 1.75), (9.3, 1.45), stroke: 0.9pt + warn, mark: arrow(warn))
  unit(draw, (7.6, 0.8), (11.0, 1.4), tiny[两条线程一起进了临界区], bad: true)
  content((0, 0.3), anchor: "north-west", note(13.5)[
    两百万轮里实测互斥被破坏 12 到 32 次。补上一条 `mfence` 之后一次也不发生；
    而去掉 `volatile`，编译器会把循环里的读提到循环外面，程序直接停不下来。])
})
