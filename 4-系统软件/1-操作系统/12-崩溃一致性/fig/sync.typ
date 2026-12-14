// 第 6 步：一次写要穿过哪几层才算落盘，各层停在哪里由 ../code/c6.c 在本机实测的耗时标出。
// 蓝色是数据所在的位置，红色标出每个调用把保证推进到哪一层。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let layers = ([应用的缓冲区], [内核的页缓存], [块层的请求队列], [设备自己的写缓存],
    [真正的存储介质])
  for (i, nm) in layers.enumerate() {
    let yy = 4.0 - i * 0.78
    rect((0, yy), (4.0, yy + 0.58), radius: 0.08, stroke: 0.8pt + ink,
      fill: if i == 4 { accent.lighten(80%) } else { grey })
    content((2.0, yy + 0.29), align(center, tiny(nm)))
    if i < 4 { line((2.0, yy), (2.0, yy - 0.2), stroke: 0.8pt + ink, mark: arrow(ink)) }
  }
  // 各个调用把保证推进到哪一层
  let mark_(yy, x, body) = {
    line((4.15, yy), (x, yy), stroke: 0.9pt + warn, mark: arrow(warn))
    content((x + 0.1, yy), anchor: "west", tiny(text(fill: warn, body)))
  }
  mark_(3.49, 5.0, [write 返回：数据只到了这一层，实测每次 4.3 微秒，折合每秒 905 MiB])
  mark_(0.85, 5.0, [fsync、fdatasync 返回：穿过了全部四层，实测每次 2212 微秒，是前者的 512 倍])
  content((0.0, -0.5), anchor: "north-west", tiny[
    最后一层要靠设备老实地执行刷缓存命令，否则上面所有的次序保证都落空。])
})
