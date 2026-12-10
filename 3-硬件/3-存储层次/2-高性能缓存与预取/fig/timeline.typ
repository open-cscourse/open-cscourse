// 时间模型：阻塞缓存让处理器等每次访存完成，非阻塞缓存让缺失的访存在时间上重叠。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let X(t) = t * 0.62
  // 一次访存：从发出时刻 t0 起持续 len 个周期；缺失用较长的条
  let bar(y, t0, len, body, new: false) = {
    rect((X(t0), y), (X(t0 + len), y + 0.8), radius: 0.08, stroke: 0.9pt + if new { accent } else { ink },
      fill: if new { accent.lighten(82%) } else { grey })
    content(((X(t0) + X(t0 + len)) / 2, y + 0.4), small(body), anchor: "center")
  }
  let panel(y0, title, rows, new) = {
    content((-0.3, y0 + 4.55), text(weight: "bold", fill: if new { accent } else { ink }, title), anchor: "west")
    for (i, (t0, len, body)) in rows.enumerate() {
      let y = y0 + 3.2 - i * 1.0
      content((-0.3, y + 0.4), small[访存 #(i + 1)], anchor: "east")
      bar(y, t0, len, body, new: new)
    }
    line((0, y0 - 0.2), (X(38), y0 - 0.2), stroke: 0.8pt + ink, mark: arrow(ink))
    content((X(38), y0 - 0.3), small[时间], anchor: "north")
  }
  panel(7.0, [阻塞缓存：处理器等每次访存完成才发下一次],
    ((0, 11.6, [缺失]), (11.6, 11.6, [缺失]), (23.2, 1.6, [命中]), (24.8, 11.6, [缺失])), false)
  panel(0, [非阻塞缓存：处理器不等缺失，每个周期发出一次访存],
    ((0, 11.6, [缺失]), (1, 11.6, [缺失]), (2, 1.6, [命中]), (3, 11.6, [缺失])), true)
  line((X(36.4), 7.0), (X(36.4), 11.9), stroke: (paint: ink, dash: "dashed", thickness: 0.7pt))
  line((X(14.6), 0), (X(14.6), 4.9), stroke: (paint: accent, dash: "dashed", thickness: 0.7pt))
  content((X(36.4), 6.0), small[全部完成], anchor: "north")
  content((X(14.6), -1.1), text(size: 6.5pt, fill: accent)[全部完成，不到阻塞缓存的一半时间], anchor: "north")
})
