// 第 6 步：三种创建方式的耗时。每条由 ../code/p6.c 在本机反复启动 /bin/true 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 4.0
  let sx = 3.4                       // 每毫秒多少厘米
  let rows = (
    ([`fork` + `execve`], 1.0, 2.1, true),
    ([`vfork` + `execve`], 0.78, 0.79, false),
    ([`posix_spawn`], 0.77, 0.78, false),
  )
  for (k, (nm, a, b, hot)) in rows.enumerate() {
    let y = 3.3 - k * 1.1
    content((x0 - 0.2, y + 0.35), anchor: "east", small(nm))
    rect((x0, y + 0.42), (x0 + a * sx, y + 0.72), stroke: 0.6pt + ink, fill: grey)
    content((x0 + a * sx + 0.12, y + 0.57), anchor: "west", small[#a 毫秒，占 1 MiB])
    rect((x0, y + 0.04), (x0 + b * sx, y + 0.34), stroke: 0.6pt + if hot { warn } else { ink },
      fill: if hot { warn.lighten(85%) } else { accent.lighten(85%) })
    content((x0 + b * sx + 0.12, y + 0.19), anchor: "west",
      small(text(fill: if hot { warn } else { ink })[#b 毫秒，占 1 GiB]))
  }
  // 刻度
  line((x0, 0.9), (x0 + 2.4 * sx, 0.9), stroke: 0.7pt + ink, mark: arrow(ink))
  for v in (0, 0.5, 1.0, 1.5, 2.0) {
    line((x0 + v * sx, 0.9), (x0 + v * sx, 1.02), stroke: 0.7pt + ink)
    content((x0 + v * sx, 0.8), anchor: "north", small[#v])
  }
  content((x0 + 2.4 * sx + 0.15, 0.9), anchor: "west", small[毫秒])
  content((0, 0.2), anchor: "west", small[
    只有 `fork` 加 `execve` 这一条随进程变大，多出来的一毫秒是建起又拆掉 2 MiB 页表的账。])
  content((0, -0.25), anchor: "west", small[
    `posix_spawn` 在 glibc 2.24 以后用 `clone` 加 `CLONE_VM` 与 `CLONE_VFORK` 实现，根本不碰页表。])
})
