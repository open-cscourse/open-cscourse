// 各种操作的延迟，横轴取对数。右栏把 1 纳秒放大成 1 秒。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
// 名字、延迟（纳秒）、显示的数值、放大后的时间
#let rows = (
  ([一个时钟周期], 0.3, [0.3 ns], [0.3 秒]),
  ([读一级缓存], 1, [1 ns], [1 秒]),
  ([读内存], 100, [100 ns], [约 2 分钟]),
  ([固态盘随机读], 1e5, [约 100 µs], [约 1 天]),
  ([数据中心内往返一次], 5e5, [约 0.5 ms], [约 6 天]),
  ([机械硬盘寻道], 1e7, [约 10 ms], [约 4 个月]),
  ([跨大洲往返一次], 1.5e8, [约 150 ms], [约 5 年]),
)
#canvas(length: 0.8cm, {
  import draw: *
  let x0 = 4.6
  let sc = 1.0     // 每个数量级的长度
  let lg(t) = calc.log(t / 0.1, base: 10) * sc
  let h = 0.62
  let n = rows.len()
  for (i, (name, t, s, hum)) in rows.enumerate() {
    let y = (n - 1 - i) * 0.85
    content((x0 - 0.2, y + h / 2), anchor: "east", name)
    rect((x0, y), (x0 + lg(t), y + h), fill: accent.lighten(if i < 2 { 55% } else { 20% }), stroke: none)
    content((x0 + lg(t) + 0.15, y + h / 2), anchor: "west", text(size: 8pt, s))
    content((x0 + 12.4, y + h / 2), anchor: "west", text(size: 8pt, fill: accent, hum))
  }
  // 刻度
  let yb = -0.35
  line((x0, yb), (x0 + 9.5 * sc, yb), stroke: 0.8pt + ink)
  for (k, lab) in ((0, [0.1 ns]), (1, [1 ns]), (4, [1 µs]), (7, [1 ms]), (9, [100 ms])) {
    line((x0 + k * sc, yb), (x0 + k * sc, yb - 0.15), stroke: 0.8pt + ink)
    content((x0 + k * sc, yb - 0.45), text(size: 7.5pt, lab))
  }
  content((x0 + 4.75, yb - 1.0), text(size: 7.5pt)[横轴每一格相差十倍])
  content((x0 + 12.4, (n - 1) * 0.85 + 1.1), anchor: "west", text(size: 8pt, fill: accent, weight: "bold")[若 1 纳秒是 1 秒])
})
