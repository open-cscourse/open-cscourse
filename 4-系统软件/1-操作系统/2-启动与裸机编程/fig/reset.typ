// 第 0 步：qemu virt 机器复位之后的样子。左边是这台机器的物理地址空间，地址标在每一段的下沿；
// 右边是复位向量 ROM 里那六条指令，它们把控制交给 0x80000000 处我们自己的程序。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 6.3), anchor: "south-west", small[virt 机器的物理地址空间])
  let row(y, h, addr, name, new) = {
    unit(draw, (0, y), (3.3, y + h), small(name), new: new)
    content((-0.1, y + 0.02), anchor: "east", mono(addr))
  }
  row(5.2, 1.0, "0x80000000", [主存 128 MiB，内核与数据\ 都放在这里], true)
  row(4.3, 0.8, "0x10001000", [virtio 等设备], false)
  row(3.4, 0.8, "0x10000000", [16550 串口，写它的\ 第 0 个字节就是发送], true)
  row(2.5, 0.8, "0x00100000", [sifive,test0 复位设备], true)
  row(1.6, 0.8, "0x00001000", [复位向量 ROM], true)
  row(0.7, 0.8, "0x00000000", [（空）], false)
  content((-0.1, 6.2), anchor: "east", mono("0x88000000"))
  unit(draw, (5.6, 2.3), (10.0, 5.3), align(left, mono[
    auipc t0, 0\
    addi  a2, t0, 40\
    csrr  a0, mhartid\
    ld    a1, 32(t0)\
    ld    t0, 24(t0)\
    jr    t0
  ]), new: true)
  content((7.8, 5.4), anchor: "south", small[复位向量 ROM 里的六条指令])
  line((3.3, 2.0), (4.6, 2.0), (4.6, 3.8), (5.6, 3.8), stroke: 1pt + accent, mark: arrow(accent))
  content((4.7, 2.05), anchor: "south-west", small(text(fill: accent)[复位后取的第一条指令]))
  content((10.2, 4.6), anchor: "west", small[a0 ← 本 hart 的编号])
  content((10.2, 4.0), anchor: "west", small[a1 ← 设备树的地址])
  content((10.2, 3.1), anchor: "west", small[t0 ← 起始地址])
  line((10.0, 2.6), (10.8, 2.6), (10.8, 0.95), (4.0, 0.95), (4.0, 5.7), (3.3, 5.7),
    stroke: 1pt + accent, mark: arrow(accent))
  content((5.2, 1.0), anchor: "south-west", small(text(fill: accent)[jr t0 跳到 0x80000000]))
})
