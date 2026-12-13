// 第 1 步：中断的通路。蓝色是这一步新接上的部分：设备的中断使能位、平台级中断控制器、
// 以及处理器里的两个使能位。认领与完成两次寄存器访问是 PLIC 规定的握手。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  let gr = arrow(ink)
  unit(draw, (0, 3.2), (2.2, 4.6), [串口\ \ IER 置上发送位], new: true)
  unit(draw, (3.4, 3.2), (6.4, 4.6), [平台级中断控制器\ 0x0c000000\ 优先级、使能位图、阈值], new: true)
  unit(draw, (7.6, 3.2), (9.6, 4.6), [处理器\ \ mie 第 11 位\ mstatus 第 3 位], new: true)
  unit(draw, (10.8, 3.2), (13.0, 4.6), [`trapvec`\ 存 31 个寄存器\ 再 `mret` 装回])
  line((2.2, 3.9), (3.4, 3.9), stroke: 1pt + accent, mark: ar)
  content((2.8, 4.0), anchor: "south", small(text(fill: accent)[10 号线]))
  line((6.4, 3.9), (7.6, 3.9), stroke: 1pt + accent, mark: ar)
  content((7.0, 4.0), anchor: "south", small(text(fill: accent)[外部中断]))
  line((9.6, 3.9), (10.8, 3.9), stroke: 1pt + ink, mark: gr)
  content((10.2, 4.0), anchor: "south", small[mcause 最高位 1])
  unit(draw, (10.8, 1.5), (13.0, 2.5), [处理函数\ 送下一个字节])
  line((11.9, 3.2), (11.9, 2.5), stroke: 1pt + ink, mark: gr)
  line((10.8, 2.0), (4.9, 2.0), stroke: 1pt + accent, mark: ar)
  line((4.9, 2.0), (4.9, 3.2), stroke: 1pt + accent, mark: ar)
  content((5.1, 1.85), anchor: "north-west",
    small(text(fill: accent)[读认领寄存器问清是哪个设备，处理完再把同一个号写回去]))
  content((0, 1.2), anchor: "north-west", small[
    实测一次中断共 113 拍，其中进出陷入 77 拍、处理函数本体 36 拍。送同样 56 个字节要 57 次中断共 6400 拍，\
    而轮询只要 621 拍：qemu 的串口瞬时就绪，等待的那一项为零，中断的固定开销就全露出来了。])
})
