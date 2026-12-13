// 第 4 步：等一个信号的六种写法，各自的墙上时间与处理器时间由 ../code/s4.c 实测。
// 中间一行画出 pause 丢掉信号的那个窗口：解除屏蔽与挂起之间隔着一条指令。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 3.5
  let u = 2.4                                  // 每秒折合 2.4 厘米
  let rows = (
    ([忙等 `while (!got);`], 0.20, 0.20, warn, [烧掉一个核]),
    ([睡一秒再查 `sleep(1)`], 0.20, 0.00, luma(120), [处理函数一跑，这次 sleep 就提前返回]),
    ([不用信号，定期查一次], 1.00, 0.00, warn, [醒来的粒度就是迟到的上限]),
    ([解除屏蔽再 `pause()`], 1.00, 0.00, warn, [信号落进窗口里，靠 alarm 才醒]),
    ([`sigsuspend(&prev)`], 0.00, 0.00, accent, [没有窗口，待处理的信号立刻送达]),
    ([`sigwait(&set, &sig)`], 0.20, 0.00, accent, [同步取走，不进处理函数]),
  )
  for (i, (name, wall, cpu, col, note)) in rows.enumerate() {
    let y = 4.3 - i * 0.62
    content((x0 - 0.15, y + 0.17), anchor: "east", tiny(name))
    rect((x0, y), (x0 + wall * u + 0.02, y + 0.34),
      fill: col.lighten(70%), stroke: 0.4pt + col)
    if cpu > 0 {
      rect((x0, y + 0.08), (x0 + cpu * u, y + 0.26), fill: col, stroke: none)
    }
    content((x0 + wall * u + 0.12, y + 0.17), anchor: "west",
      tiny[#(calc.round(wall, digits: 2)) s　#note])
  }
  // 时间轴
  line((x0, 0.35), (x0 + 1.25 * u, 0.35), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0.0, 0.5, 1.0) {
    line((x0 + c * u, 0.35), (x0 + c * u, 0.24), stroke: 0.7pt + ink)
    content((x0 + c * u, 0.18), anchor: "north", tiny[#c s])
  }
  // 图例
  rect((0.0, 0.2), (0.3, 0.44), fill: warn.lighten(70%), stroke: 0.4pt + warn)
  content((0.38, 0.32), anchor: "west", tiny[等待的墙上时间])
  rect((1.75, 0.24), (2.05, 0.4), fill: warn, stroke: none)
  content((2.13, 0.32), anchor: "west", tiny[其中耗掉的处理器时间])
})
