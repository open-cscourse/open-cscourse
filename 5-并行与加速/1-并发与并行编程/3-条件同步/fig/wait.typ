// 第 1 步：四种等法的代价。左边是没花在有效工作上的处理器时间，右边是条件成立之后
// 又过了多久才真正动起来（对数刻度）。蓝色是这一步新加的三种睡法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([忙等], 0.251, 1.8, false),
    ([睡 10 微秒], 0.035, 57.5, true),
    ([睡 100 微秒], 0.023, 147.0, true),
    ([睡 1 毫秒], 0.023, 662.0, true),
  )
  let y0 = 2.55
  // 左：浪费掉的处理器时间，线性刻度
  content((2.0, y0 + 0.75), anchor: "south", small[没花在有效工作上的处理器时间（秒）])
  line((2.0, y0 + 0.5), (6.8, y0 + 0.5), stroke: 0.6pt + luma(150))
  for (i, t) in ((0, [0]), (1, [0.1]), (2, [0.2]), (3, [0.3])) {
    let x = 2.0 + i * 1.5
    line((x, y0 + 0.44), (x, y0 + 0.5), stroke: 0.6pt + luma(150))
    content((x, y0 + 0.56), anchor: "south", tiny(t))
  }
  // 右：唤醒延迟，对数刻度
  content((9.5, y0 + 0.75), anchor: "south", small[条件成立到真正动起来（微秒，对数）])
  line((8.0, y0 + 0.5), (11.1, y0 + 0.5), stroke: 0.6pt + luma(150))
  for (i, t) in ((0, [1]), (1, [10]), (2, [100]), (3, [1000])) {
    let x = 8.0 + i * 1.0
    line((x, y0 + 0.44), (x, y0 + 0.5), stroke: 0.6pt + luma(150))
    content((x, y0 + 0.56), anchor: "south", tiny(t))
  }
  for (i, row) in rows.enumerate() {
    let (name, waste, delay, new) = row
    let y = y0 - 0.1 - i * 0.62
    let c = if new { accent } else { warn }
    content((1.85, y + 0.17), anchor: "east", small(name))
    bar(draw, 2.0, y, waste / 0.2 * 1.5, 0.34, c, [#waste])
    bar(draw, 8.0, y, calc.log(delay) * 1.0, 0.34, c, [#delay])
  }
  content((0.0, 0.30), anchor: "north-west", small[
    睡得越久省下的处理器越多，代价是醒得越晚；睡 1 毫秒时整件事还从 0.24 秒变成 0.65 秒。])
})
