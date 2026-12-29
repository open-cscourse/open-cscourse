#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.10), (8.45, 7.55), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(25%))
  content((4.22, 7.12), anchor: "center", text(fill: accent)[持久内存崩溃一致性])

  box(draw, (0.35, 5.30), (8.10, 6.65), small[处理器与易失 SRAM 缓存\ 后台按任意顺序驱逐脏行], bg: bad.lighten(92%), c: bad)

  line((2.15, 5.30), (2.15, 4.65), stroke: 0.85pt + bad, mark: arrow(bad))
  line((6.30, 5.30), (6.30, 4.65), stroke: 0.85pt + okcol, mark: arrow(okcol))

  box(draw, (0.35, 2.65), (3.95, 4.65), small[无序驱逐陷阱\ 标志先落盘\ 断电记录损坏], bg: white, c: bad)
  box(draw, (4.50, 2.65), (8.10, 4.65), small[保序持久协议\ 日志配 `clwb`\ 经 `sfence` 保序], bg: okcol.lighten(90%), c: okcol)

  line((2.15, 2.65), (2.15, 2.00), stroke: 0.85pt + bad, mark: arrow(bad))
  line((6.30, 2.65), (6.30, 2.00), stroke: 0.85pt + okcol, mark: arrow(okcol))

  box(draw, (0.35, 0.40), (8.10, 2.00), small[ADR 掉电保护域与持久内存\ 电容保障写队列断电排空], bg: accent.lighten(90%), c: accent)

  rect((9.00, 0.10), (17.65, 7.55), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(25%))
  content((13.32, 7.12), anchor: "center", text(fill: accent)[CXL.mem 内存池化解耦])

  let hosts = (
    (9.35, [主机甲\ 内存紧]),
    (12.05, [主机乙\ 内存闲]),
    (14.75, [主机丙\ 突发峰值]),
  )
  for (hx, htxt) in hosts {
    box(draw, (hx, 5.30), (hx + 2.50, 6.65), small[#htxt], bg: white, c: ink)
    line((hx + 1.25, 5.30), (hx + 1.25, 4.50), stroke: 0.85pt + accent, mark: biarrow(accent))
  }

  box(draw, (9.35, 2.85), (17.25, 4.50),
    small[CXL 互连交换机（CXL.mem）\ 64 B 缓存行直访，约 200 至 300 ns],
    bg: accent.lighten(90%), c: accent)

  line((11.20, 2.85), (11.20, 2.15), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((15.40, 2.85), (15.40, 2.15), stroke: 0.85pt + okcol, mark: arrow(okcol))

  box(draw, (9.35, 0.40), (13.10, 2.15), small[共享内存池 A\ 按需弹性借出], bg: okcol.lighten(90%), c: okcol)
  box(draw, (13.50, 0.40), (17.25, 2.15), small[共享内存池 B\ 消除搁浅内存], bg: okcol.lighten(90%), c: okcol)
})
