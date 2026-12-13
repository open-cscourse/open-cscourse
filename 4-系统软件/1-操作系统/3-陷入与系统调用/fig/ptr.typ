// 第 4 步：参数里带着一个用户态的指针。同一条 sys_write 收到三个指针，
// 不检查的那一版（红）泄密并且被打死，查过边界的那一版（蓝）两次都退回错误码。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 3.9), anchor: "south-west", small[用户交出的指针])
  content((3.4, 3.9), anchor: "south-west", small[不检查，照着它读])
  content((8.2, 3.9), anchor: "south-west", small[先查边界，再逐字节抄进内核])
  let row(y, a, b, c) = {
    unit(draw, (0, y), (3.2, y + 0.85), small(a))
    unit(draw, (3.4, y), (8.0, y + 0.85), small(b), bad: y < 2.8)
    unit(draw, (8.2, y), (13.0, y + 0.85), small(c), new: true)
  }
  row(2.9, [`own`，落在用户那一段里], [把用户自己的那行字印出来], [查过之后照样印出来])
  row(1.9, [`ksecret`，内核的只读数据], [内核的数据原样印给了用户], [返回 $-1$，`errno` 置 14])
  row(0.9, [0x90000000，谁也没有], [内核自己取数访问故障\ 没有第二道防线，只能停机], [返回 $-1$，`errno` 置 14])

  content((0, 0.55), anchor: "north-west", small[`copyin` 要查的三件事])
  let chk(x, a) = unit(draw, (x, -0.65), (x + 4.2, -0.05), small(a), new: true)
  chk(0.0, [长度不超过内核的缓冲区])
  chk(4.4, [整个区间落在用户那一段里])
  chk(8.8, [`src + len` 这个加法不溢出])
})
