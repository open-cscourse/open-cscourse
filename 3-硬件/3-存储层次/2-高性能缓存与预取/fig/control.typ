// 预取的控制：统计一段时间内发出的预取数和被用到的预取数，据此调整预取度。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  unit(draw, (0, 3.0), (4.6, 5.4), [预取器\ #small[预取度 d]])
  unit(draw, (8.4, 3.0), (13.0, 5.4), [缓存], new: false)
  unit(draw, (8.4, -1.4), (13.0, 1.0), [计数器\ #small[发出数、用到数、迟到数]], new: true)
  unit(draw, (0, -1.4), (4.6, 1.0), [控制器\ #small[每隔一段时间比较阈值]], new: true)
  line((4.6, 4.2), (8.4, 4.2), stroke: 1pt + ink, mark: arrow(ink))
  content((6.5, 4.45), small[发出预取], anchor: "south")
  line((10.7, 3.0), (10.7, 1.0), stroke: w, mark: arrow(accent))
  content((10.9, 2.0), text(size: 6.5pt, fill: accent)[每次预取和\ 用到都计数], anchor: "west")
  line((8.4, 0.0), (4.6, 0.0), stroke: w, mark: arrow(accent))
  line((2.3, 1.0), (2.3, 3.0), stroke: w, mark: arrow(accent))
  content((2.5, 2.0), text(size: 6.5pt, fill: accent)[调整预取度], anchor: "west")
  // 规则表
  content((15.4, 6.0), text(weight: "bold", fill: accent)[调整规则的一个例子], anchor: "west")
  let rules = (([准确率高，且迟到的多], [加大预取度]), ([准确率高，且很少迟到], [保持不变]), ([准确率低], [减小预取度，直到停止预取]))
  for (i, (c, a)) in rules.enumerate() {
    let y = 3.9 - i * 1.5
    rect((15.4, y), (20.2, y + 1.2), stroke: 0.8pt + accent, fill: white)
    content((17.8, y + 0.9), small(c), anchor: "center")
    content((17.8, y + 0.35), text(size: 6.5pt, fill: accent, a), anchor: "center")
  }
})
