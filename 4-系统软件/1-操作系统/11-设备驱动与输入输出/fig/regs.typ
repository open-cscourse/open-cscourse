// 第 0 步：串口的几个寄存器映射在物理地址上，轮询式发送就是在这两个地址之间来回。
// 地址与位定义取自本机解析出的设备树与 16550 的寄存器编号。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  unit(draw, (0, 2.6), (2.4, 4.4), [处理器\ \ 一条 `lbu`\ 一条 `sb`])
  content((7.4, 4.55), anchor: "south", small[物理地址空间])
  unit(draw, (3.6, 3.7), (11.2, 4.4), [主存 0x80000000 起 128 MiB])
  unit(draw, (3.6, 0.6), (11.2, 3.5), [], new: true, bg: accent.lighten(94%))
  content((7.4, 3.3), small(text(fill: accent)[串口窗口 0x10000000 起 256 字节，设备树报的中断号是 10]))
  let regs = (
    ("0x10000000", "THR / RHR", "写它是发送一个字节，读它是取走收到的字节"),
    ("0x10000001", "IER", "收与发各一位，开了设备才会来找处理器"),
    ("0x10000003", "LCR", "数据格式，最高位置上时头两个地址变成分频值"),
    ("0x10000005", "LSR", "第 0 位是有数据可读，第 5 位是可以再发"),
  )
  for (i, (addr, nm, note)) in regs.enumerate() {
    let y = 2.6 - i * 0.52
    rect((3.9, y), (10.9, y + 0.44), stroke: 0.6pt + accent, fill: white)
    content((4.7, y + 0.22), small(raw(addr)))
    content((5.9, y + 0.22), small(raw(nm)))
    content((7.0, y + 0.22), anchor: "west", small(note))
  }
  line((2.4, 3.4), (3.1, 3.4), (3.1, 1.26), (3.9, 1.26), stroke: 1pt + accent, mark: ar)
  content((2.45, 0.8), anchor: "west", small(text(fill: accent)[读 LSR，等第 5 位置上]))
  line((2.4, 3.0), (3.45, 3.0), (3.45, 2.82), (3.9, 2.82), stroke: 1pt + accent, mark: ar)
  content((1.2, 2.5), anchor: "north", small(text(fill: accent)[写 THR]))
  content((0, 0.3), anchor: "north-west", small[
    实测 56 个字节读了 56 次 LSR、占 621 拍，每字节 11 拍。])
})
