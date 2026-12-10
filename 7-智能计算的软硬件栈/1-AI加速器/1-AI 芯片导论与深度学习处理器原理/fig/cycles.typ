// 标量处理器上每完成一次乘加所花的周期，按指令的类别分解。数据来自 ../code 的第 1 到 3 步。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.46                      // 每个周期的长度
  let cut = 19.0                    // 超过这里的部分画成折断
  let rows = (
    ([标量处理器，每次访存都等主存], 202.35, 1.0, 4.01, [207.4]),
    ([加上 32 KiB 的一级缓存], 11.17, 1.0, 4.01, [16.2]),
    ([把循环分块], 10.18, 1.0, 4.01, [15.2]),
    ([假定访存不花时间], 2.00, 1.0, 4.01, [7.0]),
  )
  let cols = (grey, accent, accent.lighten(55%))
  let edge = (ink, accent, accent.darken(10%))
  for (r, (name, mem, mac, ctrl, total)) in rows.enumerate() {
    let y = -r * 0.9
    content((-0.25, y + 0.28), anchor: "east", small(name))
    let x = 0.0
    for (i, v) in (mem, mac, ctrl).enumerate() {
      let w = calc.min(v, cut - x)
      if w > 0.001 {
        rect((x * u, y), ((x + w) * u, y + 0.56), fill: cols.at(i), stroke: 0.5pt + edge.at(i))
        if w * u > 0.5 {
          content(((x + w / 2) * u, y + 0.28),
            text(size: 6pt, fill: if i == 1 { white } else { ink })[#calc.round(v, digits: 1)])
        }
      }
      x += v
    }
    if x > cut {                    // 第一条太长，在折断处画一个折线标记
      let b = cut * u
      line((b, y), (b + 0.12, y + 0.18), (b, y + 0.38), (b + 0.12, y + 0.56),
        stroke: 1pt + white)
      line((b + 0.06, y - 0.04), (b + 0.18, y + 0.18), (b + 0.06, y + 0.38),
        (b + 0.18, y + 0.6), stroke: 0.8pt + ink)
    }
    content((calc.min(x, cut) * u + 0.3, y + 0.28), anchor: "west",
      small[共 #total 个周期])
  }
  // 横轴
  line((0, -3.3), (cut * u + 0.1, -3.3), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0, 4, 8, 12, 16) {
    line((c * u, -3.3), (c * u, -3.42), stroke: 0.8pt + ink)
    content((c * u, -3.55), small[#c], anchor: "north")
  }
  content((cut * u / 2, -3.95), small[每次乘加花掉的周期数], anchor: "north")
  // 图例
  let leg = ((0, [等待与发起访存]), (3.6, [乘加]), (5.4, [地址计算与循环控制]))
  for (i, (x, t)) in leg.enumerate() {
    rect((x, 0.95), (x + 0.3, 1.21), fill: cols.at(i), stroke: 0.5pt + edge.at(i))
    content((x + 0.4, 1.08), anchor: "west", small(t))
  }
})
