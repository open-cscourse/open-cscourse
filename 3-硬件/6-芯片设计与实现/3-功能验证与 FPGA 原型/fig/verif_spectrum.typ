// Speed vs debug visibility spectrum
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0, 6.45), (17.2, 7.35),
    [*验证与执行平台谱系：20 亿周期启动操作系统的速度与可见性折中*],
    bg: accent.lighten(92%), c: accent)

  let rows = (
    ([*软件 RTL 仿真*], [5 kHz], [耗时 4.63 天], [全芯片任意信号随时回溯], accent, 2.2),
    ([*商用硬件仿真器*], [2 MHz], [耗时 16.7 分钟], [全片波形采样与软硬联调], warm, 5.1),
    ([*FPGA 原型平台*], [50 MHz], [耗时 40.0 秒], [直连真实外设，触发窗口采样], okcol, 8.2),
    ([*量产定制硅片*], [2 GHz], [耗时 1.0 秒], [掩膜固化，仅靠测试链观测], bad, 11.2),
  )

  for i in range(4) {
    let yt = 6.05 - i * 1.48
    let yb = yt - 1.18
    let (nm, fq, tm, vis, col, bw) = rows.at(i)
    rect((0, yb), (14.5, yt), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + col)
    boxnode(draw, (0.22, yb + 0.16), (3.95, yt - 0.16),
      small[#text(fill: col)[#nm]\ #fq], bg: white, c: col)
    rect((4.22, yb + 0.64), (4.22 + bw * 0.52, yt - 0.18), radius: 0.08,
      fill: col.lighten(78%), stroke: 0.65pt + col)
    content((10.55, yb + 0.80), anchor: "west", small[*#tm*])
    content((4.25, yb + 0.30), anchor: "west", tiny[#vis])
  }

  // Right vertical trade-off axis indicators
  line((15.2, 5.85), (15.2, 0.55), stroke: 1.0pt + okcol, mark: arrow(okcol))
  content((15.45, 4.35), anchor: "west", tiny(text(fill: okcol)[*运行速度*\ 跨 6 个数量级]))

  line((16.8, 0.55), (16.8, 5.85), stroke: 1.0pt + accent, mark: arrow(accent))
  content((15.45, 1.95), anchor: "west", tiny(text(fill: accent)[*信号可见性*\ 越往上越完整]))
})
