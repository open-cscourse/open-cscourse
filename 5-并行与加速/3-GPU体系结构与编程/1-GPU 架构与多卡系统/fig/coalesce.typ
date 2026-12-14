// 第 4 步：一条访存指令的地址落在几个事务里。为了画得下，图里把一条指令画成 8 条通道、
// 一个事务画成 8 个元素，比例与 32 条通道、一个事务 8 个元素的真实情形一致。
// 事务数与有效比例由 ../code/g4.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let sw = 0.52
  let row(y, name, idx, tag) = {
    content((-0.2, y + 0.9), anchor: "east", small(name))
    for l in range(8) {
      rect((l * sw, y + 0.75), (l * sw + sw - 0.06, y + 1.05),
        stroke: 0.4pt + accent.darken(10%), fill: accent.lighten(80%))
      content((l * sw + (sw - 0.06) / 2, y + 0.9), tiny[#idx(l)])
    }
    let hit = ()
    for l in range(8) { hit.push(calc.quo(idx(l), 8)) }
    let seen = ()
    for h in hit { if not seen.contains(h) { seen.push(h) } }
    for s in range(8) {
      let used = seen.contains(s)
      rect((s * sw, y), (s * sw + sw - 0.06, y + 0.3),
        stroke: 0.4pt + if used { accent.darken(10%) } else { luma(205) },
        fill: if used { accent.lighten(68%) } else { white })
      content((s * sw + (sw - 0.06) / 2, y + 0.15), tiny[#s])
    }
    for l in range(8) {
      line((l * sw + (sw - 0.06) / 2, y + 0.75), (hit.at(l) * sw + (sw - 0.06) / 2, y + 0.3),
        stroke: 0.3pt + luma(160))
    }
    content((8 * sw + 0.25, y + 0.5), anchor: "west", small(tag))
  }
  row(3.7, [连续], l => l, [1 个事务，有效比例 1])
  row(2.0, [跨步 2], l => l * 2, [2 个事务，有效比例 1/2])
  row(0.3, [跨步 8], l => l * 8, [8 个事务，有效比例 1/8])
  content((-1.5, -0.15), anchor: "north-west", small[
    上面一行是 8 条通道各取第几个元素，下面一行是这些元素落在哪几个事务里。\
    真的跑起来是 32 条通道：连续下标时整层 8192 个取数事务，跨步 8 个元素时 65536 个，\
    周期数从 36103 涨到 73925。])
})
