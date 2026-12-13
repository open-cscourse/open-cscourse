// 机制与策略分开放。蓝色的机制留在内核里，灰色的策略挂在外面，换掉它不必改内核。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([时钟中断与上下文切换], [由 `nice` 定的权重决定谁跑多久],
     [权重表里 nice 0 是 1024，nice 5 是 335。实测两个进程分到 1.337 秒和 0.439 秒，比值 3.05，而 1024 比 335 是 3.06]),
    ([页表、换页与回收的通路], [`/proc/sys/vm` 下的参数决定何时换出],
     [本机 `swappiness` 是 60，透明大页是 `always`，两者都可以在运行时改写]),
    ([文件上的权限位与检查], [每个文件的权限决定谁能打开],
     [内核只认权限位，至于某个文件该给谁看，是管理员写上去的]),
  )
  let x = (0.0, 4.4, 8.6, 14.4)
  let head = ([内核里的机制], [外面挂着的策略], [本机能看到的证据])
  for (k, h) in head.enumerate() {
    content(((x.at(k) + x.at(k + 1)) / 2, 4.2), small(if k == 0 { text(fill: accent, h) } else { h }))
  }
  for (r, row) in rows.enumerate() {
    let y = 3.0 - r * 1.1
    for (k, cell) in row.enumerate() {
      let hit = k == 0
      rect((x.at(k) + 0.05, y), (x.at(k + 1) - 0.05, y + 0.95), radius: 0.05,
        stroke: 0.6pt + (if hit { accent } else { ink }),
        fill: if hit { accent.lighten(90%) } else { grey })
      content(((x.at(k) + x.at(k + 1)) / 2, y + 0.475),
        box(width: (x.at(k + 1) - x.at(k) - 0.4) * 1cm,
          par(leading: 0.4em, text(size: 6.4pt, fill: if hit { accent } else { ink }, cell))))
    }
    if r < 3 {
      line((x.at(1) - 0.05, y + 0.475), (x.at(1) + 0.05, y + 0.475), stroke: 0.7pt + accent)
    }
  }
  content((0, 0.25), anchor: "west",
    small[机制变得慢，策略变得快。把两者分开，换一套策略就不必重写内核，也不必让每个程序自己去实现一遍。])
})
