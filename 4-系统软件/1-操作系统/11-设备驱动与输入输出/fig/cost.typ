// 三种办法的每字节开销。横轴是对数刻度的拍数，蓝色是处理器真正用在搬运上的拍数，
// 灰色是它什么也做不了、只能空等的拍数。数字取自第 0 到第 2 步与第 6 步的实测。
#import "common.typ": *
#show: base
#let lg(v) = (calc.log(v) + 2.0) * 1.05          // 对数刻度：0.01 拍画在原点
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ("轮询，一次一个字节", 11.0, 86805.0),
    ("中断，一次一个字节", 114.0, 0.0),
    ("中断，一次灌满 16 字节队列", 23.0, 0.0),
    ("直接存储器访问，一次 4096 字节", 0.019, 0.0),
  )
  for p in (0.01, 1, 100, 10000, 100000) {
    let x = 4.7 + lg(p)
    line((x, 0.55), (x, 3.9), stroke: 0.3pt + luma(200))
    content((x, 0.45), small(if p < 1 { "0.01" } else { str(p) }))
  }
  content((4.7 + lg(300), 0.08), small[每字节的拍数，对数刻度])
  for (i, (nm, cpu, wait)) in rows.enumerate() {
    let y = 3.5 - i * 0.72
    content((4.5, y), anchor: "east", small(nm))
    rect((4.7, y - 0.16), (4.7 + lg(cpu), y + 0.16), stroke: none, fill: accent.lighten(30%))
    content((4.7 + lg(cpu) + 0.1, y), anchor: "west",
      small(text(fill: accent)[#if cpu < 1 { "0.019" } else { str(cpu) } 拍]))
    if wait > 0 {
      rect((4.7 + lg(cpu) + 0.75, y - 0.16), (4.7 + lg(wait), y + 0.16), stroke: none, fill: luma(200))
      content((4.7 + lg(wait) + 0.1, y), anchor: "west", small[空等 86805 拍])
    }
  }
})
