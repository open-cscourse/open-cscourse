// 第 5 步的后半：同一个 clock_gettime，走 vDSO 的那条路根本不越过特权级的分界。
// 蓝色是不陷入的快速路径，灰色是进内核的那一条，纳秒数是本机实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  line((7.2, -0.3), (7.2, 3.6), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"))
  content((3.6, 3.75), small[用户态])
  content((9.5, 3.75), small[内核态])
  unit(draw, (0, 1.5), (3.0, 2.2), small[`clock_gettime`])

  line((1.5, 2.2), (1.5, 2.9), (3.4, 2.9), stroke: 1.2pt + accent, mark: arrow(accent))
  content((2.4, 3.05), small(text(fill: accent)[走 vDSO]))
  unit(draw, (3.4, 2.5), (7.0, 3.3),
    small[vDSO 的那一页映在本进程的\ 地址空间里，不必陷入], new: true)
  content((5.2, 2.3), small(text(fill: accent)[29.5 纳秒]))

  line((1.5, 1.5), (1.5, 0.8), (7.4, 0.8), stroke: 1.2pt + ink, mark: arrow(ink))
  content((3.4, 0.95), small[自己发 `syscall`])
  unit(draw, (7.4, 0.45), (11.6, 1.15), small[陷入内核，查表，执行，返回])
  content((9.5, 0.25), small[962.2 纳秒])

  content((0, -0.2), anchor: "north-west",
    small[`AT_SYSINFO_EHDR` 报出的地址与 `/proc/self/maps` 里的 `[vdso]` 完全一致])
})
