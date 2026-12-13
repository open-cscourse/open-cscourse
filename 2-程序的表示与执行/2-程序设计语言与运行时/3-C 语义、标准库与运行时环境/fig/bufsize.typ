// 缓冲区大小与系统调用次数成反比，而一次系统调用比一次内存拷贝贵两个数量级。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.4), anchor: "west",
    small[用 `setvbuf` 换上不同大小的缓冲区，逐字符写出 4000 字节，实测的 `write` 次数])
  let rows = ((64, 63), (256, 16), (1024, 4), (4096, 1))
  let x0 = 2.1
  let unitw = 6.6 / 63
  for (k, (size, n)) in rows.enumerate() {
    let y = 3.7 - k * 0.56
    content((x0 - 0.15, y + 0.2), anchor: "east", small[缓冲区 #size 字节])
    rect((x0, y), (x0 + unitw * n, y + 0.4), radius: 0.04,
      stroke: 0.7pt + accent, fill: accent.lighten(85%))
    content((x0 + unitw * n + 0.15, y + 0.2), anchor: "west",
      small(text(fill: accent)[#n 次]))
  }
  content((0, 1.5), anchor: "west",
    small[次数正好是 4000 除以缓冲区大小向上取整；不调 `setvbuf` 时库按 `st_blksize` 取 4096 字节])

  // 一次系统调用有多贵
  let by = -0.25
  content((0, 1.0), anchor: "west", small[每写出一个字节平均花掉多少时间])
  let cost = (("全缓冲，4096 字节", "4 纳秒", true), ("无缓冲，每字节一次 write", "约 1 微秒", false))
  for (k, (name, t, good)) in cost.enumerate() {
    let y = by + 0.52 - k * 0.52
    content((0.1, y + 0.2), anchor: "west", small(name))
    rect((4.3, y), (8.3, y + 0.4), radius: 0.04,
      stroke: 0.7pt + (if good { accent } else { warn }),
      fill: if good { accent.lighten(90%) } else { warn.lighten(92%) })
    content((4.45, y + 0.2), anchor: "west", small(text(fill: if good { accent } else { warn }, t)))
  }
})
