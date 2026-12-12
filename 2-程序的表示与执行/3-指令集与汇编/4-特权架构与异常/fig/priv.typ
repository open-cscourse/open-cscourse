// RISC-V 的三个特权级与 x86 的四个环对照，以及硬件保护所依靠的机制。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pale = (fill: luma(248), stroke: (dash: "dashed", paint: ink, thickness: 0.8pt))
  content((0.9, 4.25), anchor: "west", small[*RISC-V 的三个特权级*])
  unit(draw, (0.9, 3.3), (5.4, 4.05), align(center, small[U 模式，跑应用程序，权限最低]))
  unit(draw, (0.9, 2.4), (5.4, 3.15), align(center, small[S 模式，跑操作系统内核]))
  unit(draw, (0.9, 1.5), (5.4, 2.25), align(center, small[M 模式，跑固件，权限最高]))

  content((7.4, 4.25), anchor: "west", small[*x86 的四个环*])
  unit(draw, (7.4, 3.3), (11.9, 4.05), align(center, small[Ring 3，跑应用程序，权限最低]))
  rect((7.4, 2.4), (11.9, 3.15), radius: 0.1, ..pale)
  content((9.65, 2.775), align(center, small[Ring 2 与 Ring 1，几乎没有系统用到]))
  unit(draw, (7.4, 1.5), (11.9, 2.25), align(center, small[Ring 0，跑操作系统内核，权限最高]))

  line((5.4, 3.675), (7.4, 3.675), stroke: (dash: "dashed", paint: accent, thickness: 0.9pt),
    mark: both(accent))
  line((5.4, 2.775), (6.4, 2.775), (6.4, 1.875), (7.4, 1.875),
    stroke: (dash: "dashed", paint: accent, thickness: 0.9pt), mark: both(accent))
  content((6.4, 3.25), anchor: "center", text(fill: accent, small[真正用到的两级]))

  rect((0, -0.05), (11.9, 1.1), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((0.2, 0.92), anchor: "north-west", box(width: 11.5cm, text(size: 6.5pt)[
    两边都靠同一类硬件机制做保护。特权指令与大部分控制状态寄存器只在高特权级可用，地址翻译与物理内存保护限制一段程序能碰到哪些内存，而从低特权级进到高特权级只有陷入这一条受控的路径。]))
})
