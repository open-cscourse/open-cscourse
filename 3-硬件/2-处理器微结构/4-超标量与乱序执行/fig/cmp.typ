// 三个程序上各种设计的周期数对比（越少越好）。三图共用同一个长度比例；最后一条（最新加入）用蓝色。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#let unit = 0.045 // 厘米每周期，三图相同
#let panels = (
  ([KERNEL 程序，没有分支], 2.2, 4.6,
    (([单发射顺序流水线], 39), ([双发射顺序流水线], 35), ([记分板], 26), ([重命名与发射队列], 18), ([加上重排序缓冲], 19))),
  ([BRANCHY 程序，分支预测错误频繁], 3.2, 7.0,
    (([双发射顺序流水线], 69), ([记分板], 69), ([重排序缓冲（提交时冲刷）], 74), ([检查点恢复], 64))),
  ([FORWARD 程序，sw 之后紧跟读同一个地址的 lw], 2.2, 4.4,
    (([双发射顺序流水线], 15), ([记分板], 13), ([重排序缓冲], 19), ([load/store 队列], 14))),
)
#canvas(length: 1cm, {
  import draw: *
  let x0 = 0
  let pitch = 0.62
  for (title, lw, w, bars) in panels {
    content((x0, 0), anchor: "north-west", box(width: w * 1cm, text(weight: "bold", title)))
    for (i, (name, v)) in bars.enumerate() {
      let y = -1.55 - i * pitch
      let last = i == bars.len() - 1
      content((x0 + lw, y), anchor: "east", name)
      rect((x0 + lw + 0.1, y - 0.2), (x0 + lw + 0.1 + v * unit, y + 0.2), fill: if last { accent } else { luma(190) }, stroke: none)
      content((x0 + lw + 0.1 + v * unit + 0.1, y), anchor: "west", text(weight: if last { "bold" } else { "regular" }, fill: if last { accent } else { ink }, str(v)))
    }
    x0 += w + 0.5
  }
})
