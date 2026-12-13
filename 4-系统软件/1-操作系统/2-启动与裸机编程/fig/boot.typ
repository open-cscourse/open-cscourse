// 第 4 步：同一台机器的两条启动路径。上面一条没有固件，内核自己就是机器模式下的第一段代码；
// 下面一条先跑 OpenSBI，它把内核放到 0x80200000 并以监管模式交接，此后内核用 ecall 回头请它服务。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.5), anchor: "south-west", small[`-bios none`：硬件复位之后就是我们的内核])
  unit(draw, (0, 3.5), (2.6, 4.4), small[复位向量 ROM\ 0x00001000])
  unit(draw, (3.4, 3.5), (7.4, 4.4), small[内核 0x80000000\ 机器模式，串口归自己管], new: true)
  line((2.6, 3.95), (3.4, 3.95), stroke: 1pt + accent, mark: arrow(accent))
  content((3.0, 4.0), anchor: "south", small(text(fill: accent)[a0, a1]))

  content((0, 2.5), anchor: "south-west", small[默认：先跑固件，再交给内核])
  unit(draw, (0, 1.4), (2.6, 2.4), small[复位向量 ROM\ 0x00001000])
  unit(draw, (3.4, 1.4), (6.8, 2.4), small[OpenSBI v1.6\ 0x80000000，325 KiB\ 机器模式], new: true)
  unit(draw, (7.6, 1.4), (11.4, 2.4), small[内核 0x80200000\ 监管模式，satp = 0], new: true)
  line((2.6, 1.9), (3.4, 1.9), stroke: 1pt + ink, mark: arrow(ink))
  line((6.8, 2.1), (7.6, 2.1), stroke: 1pt + accent, mark: arrow(accent))
  content((7.2, 2.15), anchor: "south", small(text(fill: accent)[a0, a1]))
  line((7.6, 1.65), (6.8, 1.65), stroke: 1pt + accent, mark: arrow(accent))
  content((7.2, 1.6), anchor: "north", small(text(fill: accent)[`ecall`]))
  content((11.6, 1.9), anchor: "west", small[`putch` 与 `halt`\ 都走 `ecall`])

  content((0, 0.9), anchor: "north-west", small[
    两条路交接时的约定一样：a0 是本 hart 的编号，a1 是设备树的地址。])
})
