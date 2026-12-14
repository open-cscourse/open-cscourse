// 第 1 步：检查一个镜像要读多少个块，三档磁盘大小下的实测值取自 ../code/c1.c。
// 三次实测里文件系统的内容完全一样，涨的只是磁盘。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.03
  let bars = ((0, [2 MiB 的镜像], 14), (1, [8 MiB 的镜像], 41), (2, [32 MiB 的镜像], 149))
  for (i, label, v) in bars {
    let yy = 2.1 - i * 0.75
    rect((0, yy), (v * u, yy + 0.5), stroke: 0.7pt + accent, fill: accent.lighten(80%))
    content((-0.15, yy + 0.25), anchor: "east", tiny(label))
    content((v * u + 0.15, yy + 0.25), anchor: "west", tiny[检查要读 #v 个块])
  }
  line((0, 0.5), (0, 2.75), stroke: 0.8pt + ink)
  content((0, 2.9), anchor: "south-west", small[三次实测的内容都是同样的 40 个文件、120 个数据块])
  rect((0, -0.35), (3 * u, 0.15), stroke: 0.7pt + warn, fill: warn.lighten(80%))
  content((-0.15, -0.1), anchor: "east", tiny(text(fill: warn)[崩溃前的那一点工作量]))
  content((0.55, -0.1), anchor: "west", tiny(text(fill: warn)[只有 3 个块写]))
})
