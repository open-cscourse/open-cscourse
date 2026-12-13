// 第 6 步：同一串 69 个字节的两条时间线。上面一条每个字节来一次中断，处理器七千九百拍
// 里一件别的事也做不成；下面一条每次中断灌满设备的 16 字节队列，中断次数降到六次，
// 代价是处理函数最长的一次从 40 拍涨到 247 拍，别的设备要等的时间也跟着变长。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.3), anchor: "west", [一字节一次中断])
  content((0, 3.95), anchor: "west", small[70 次中断，共 7929 拍])
  content((0, 3.6), anchor: "west", small(text(fill: warn)[每个箭头是一次中断]))
  line((3.8, 4.1), (11.6, 4.1), stroke: 0.6pt + ink)
  for i in range(18) {
    let x = 3.85 + i * 0.43
    rect((x, 3.95), (x + 0.29, 4.25), stroke: none, fill: accent.lighten(30%))
    line((x + 0.14, 4.6), (x + 0.14, 4.3), stroke: 0.6pt + warn, mark: (end: ">", fill: warn, scale: 0.4))
  }
  content((0, 2.3), anchor: "west", [一次灌满 16 字节的队列])
  content((0, 1.95), anchor: "west", small[6 次中断，共 1596 拍])
  line((3.8, 2.1), (11.6, 2.1), stroke: 0.6pt + ink)
  for i in range(3) {
    let x = 3.85 + i * 2.55
    rect((x, 1.95), (x + 1.3, 2.25), stroke: none, fill: accent.lighten(30%))
    line((x + 0.65, 2.6), (x + 0.65, 2.3), stroke: 0.6pt + warn, mark: (end: ">", fill: warn, scale: 0.4))
    rect((x + 1.3, 1.95), (x + 2.55, 2.25), stroke: none, fill: luma(225))
  }
  content((3.85, 1.65), anchor: "north-west",
    small[蓝色是待在处理函数里的拍数，灰色是处理器可以拿去做别的事的拍数])
  content((0, 1.2), anchor: "north-west", small[
    实测每字节的开销从 114 拍降到 23 拍，而处理函数最长的一次从 40 拍涨到 247 拍。\
    同样 69 个字节，纯轮询只要 697 拍：设备一直就绪时，中断那 77 拍的进出开销是白付的。])
})
