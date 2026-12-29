#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.20), (4.4, 5.60), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((2.2, 5.26), anchor: "center", [*处理器主存域*])

  box-node(draw, (0.35, 3.05), (4.05, 4.90),
    [*CPU 计算核心*\ #small[GHz 纳秒级节拍\ 访存指令与中断]],
    bg: white, c: ink)

  line((2.20, 3.05), (2.20, 2.20), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.68))
  content((3.10, 2.62), anchor: "center", tiny[主存总线])

  box-node(draw, (0.35, 0.45), (4.05, 2.20),
    [*片外主存 DRAM*\ #small[均一同步读写访问]],
    bg: white, c: ink)

  line((4.05, 4.30), (6.05, 4.30), stroke: 0.9pt + accent, mark: arrow(accent))
  content((5.05, 4.62), anchor: "center", tiny(text(fill: accent)[读写事务]))

  line((6.05, 3.55), (4.05, 3.55), stroke: 0.9pt + bad, mark: arrow(bad))
  content((5.05, 3.22), anchor: "center", tiny(text(fill: bad)[中断请求 IRQ]))

  rect((6.05, 0.20), (11.35, 5.60), radius: 0.14, fill: panel, stroke: 0.85pt + accent)
  content((8.70, 5.26), anchor: "center", text(fill: accent)[*外设控制器寄存器窗口*])

  box-node(draw, (6.35, 3.68), (11.05, 4.90),
    [*控制寄存器 Control*\ #small[模式分频与中断使能]],
    bg: accent.lighten(90%), c: accent)

  box-node(draw, (6.35, 2.08), (11.05, 3.30),
    [*状态寄存器 Status*\ #small[就绪忙位与写一清零]],
    bg: bad.lighten(92%), c: bad)

  box-node(draw, (6.35, 0.48), (11.05, 1.70),
    [*数据缓冲寄存器 Data*\ #small[读弹出与写推入副作用]],
    bg: okcol.lighten(90%), c: okcol)

  line((11.35, 4.30), (12.55, 4.30), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  line((11.35, 2.69), (12.55, 2.69), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  line((11.35, 1.09), (12.55, 1.09), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))

  box-node(draw, (12.55, 3.68), (16.75, 4.90),
    [*键盘与异步串口*\ #small[10 B/s 至 500 kB/s]],
    bg: white, c: ink)

  box-node(draw, (12.55, 2.08), (16.75, 3.30),
    [*数字音频与显示器*\ #small[192 kB/s 至 10 GB/s]],
    bg: white, c: ink)

  box-node(draw, (12.55, 0.48), (16.75, 1.70),
    [*高速网卡与 NVMe*\ #small[10 GB/s 至 64 GB/s]],
    bg: white, c: ink)
})
