// 第 2 步：分离式虚拟队列。蓝色是设备自己读写的那几块内存。一条请求由三个描述符串成，
// 处理器只往可用环里放一个描述符号再敲门铃，4096 个字节的搬运全由设备完成。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  let gr = arrow(ink)
  unit(draw, (0, 3.9), (2.0, 5.1), [驱动\ 处理器这一侧])
  unit(draw, (11.4, 3.9), (13.4, 5.1), [设备\ virtio 块设备], new: true)
  content((5.1, 5.35), anchor: "south", small[描述符表，每项 16 字节：地址、长度、标志、下一项])
  let rows = (
    ("0", "头部 16 字节", "设备读"),
    ("1", "数据 4096 字节", "设备写"),
    ("2", "状态 1 字节", "设备写"),
  )
  for (i, (n, what, dir)) in rows.enumerate() {
    let y = 4.6 - i * 0.52
    rect((2.4, y), (6.1, y + 0.44), stroke: 0.7pt + accent, fill: white)
    content((2.65, y + 0.22), small(raw(n)))
    content((3.8, y + 0.22), small(what))
    content((5.5, y + 0.22), small(dir))
  }
  line((6.1, 4.82), (6.45, 4.82), (6.45, 4.30), (6.1, 4.30), stroke: 0.7pt + accent, mark: ar)
  line((6.1, 3.78), (6.45, 3.78), stroke: 0.7pt + accent)
  content((6.5, 3.78), anchor: "west", small(text(fill: accent)[链到此为止]))
  unit(draw, (2.4, 2.2), (9.4, 2.9), [可用环：放进链头的描述符号，再把 `idx` 加一], new: true)
  unit(draw, (2.4, 1.2), (9.4, 1.9), [已用环：设备写下链头的号与它写进去的字节数], new: true)
  line((2.0, 4.1), (2.15, 4.1), (2.15, 2.55), (2.4, 2.55), stroke: 1pt + ink, mark: gr)
  line((9.4, 2.55), (10.6, 2.55), (10.6, 3.9), stroke: 1pt + accent, mark: ar)
  content((9.5, 2.75), anchor: "west", small(text(fill: accent)[设备取走]))
  line((12.4, 3.9), (12.4, 1.55), (9.4, 1.55), stroke: 1pt + accent, mark: ar)
  content((9.6, 1.75), anchor: "west", small(text(fill: accent)[做完了写回来]))
  unit(draw, (7.6, 4.4), (9.8, 5.3), [通知寄存器\ 0x10008050], new: true)
  line((6.45, 4.95), (7.6, 4.95), stroke: 1pt + ink, mark: gr)
  line((9.8, 4.85), (10.9, 4.85), (10.9, 4.6), (11.4, 4.6), stroke: 1pt + accent, mark: ar)
  content((0, 0.9), anchor: "north-west", small[
    实测下发一条请求 58 拍、回收 25 拍，一共搬 4096 个字节，每字节不到千分之十九拍；\
    已用环里设备报的长度是 4097，因为状态字节也算它写的。])
})
