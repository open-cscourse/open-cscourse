// 左：超长指令字 VLIW；右：超前执行 runahead。蓝色是超前执行的新机制，红色是缓存缺失。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.44cm, {
  import draw: *
  let sm(t, ..a) = text(size: 6.5pt, ..a, t)
  // ---- 左图 ----
  content((8.2, 0), text(weight: "bold", size: 8pt)[超长指令字 VLIW])
  let slots = ("整数运算", "整数运算", "访存")
  for (k, s) in slots.enumerate() {
    content((3.4 + k * 4.5 + 2.1, -1.5), sm(s, fill: luma(90)))
  }
  let words = (
    ("lw x10,0(x0)", "addi x7,x7,1", "lw x11,4(x0)"),
    (none, none, none),
    ("mul x1,x10,x10", "add x8,x8,x7", none),
  )
  for (i, w) in words.enumerate() {
    let y = -3.2 - i * 1.7
    content((2.9, y), anchor: "east", [第 #(i + 1) 个字])
    rect((3.2, y - 0.7), (3.4 + 3 * 4.5 + 0.1, y + 0.7), stroke: 0.8pt + ink, radius: 0.1, fill: luma(243))
    for (k, t) in w.enumerate() {
      let x = 3.4 + k * 4.5
      if t == none {
        rect((x, y - 0.55), (x + 4.2, y + 0.55), fill: white, stroke: 0.5pt + luma(190), radius: 0.08)
        content((x + 2.1, y), text(size: 6.5pt, fill: luma(150))[nop])
      } else {
        rect((x, y - 0.55), (x + 4.2, y + 0.55), fill: white, stroke: 0.6pt + ink, radius: 0.08)
        content((x + 2.1, y), text(size: 6.5pt, t))
      }
    }
  }
  content((0, -8.2), anchor: "north-west", box(width: 16.8 * 0.44cm, text(size: 7pt)[编译器负责找出并行并排好顺序，\ 硬件不检查相关，所以没有重命名和发射队列。\ 找不到并行的槽只能放空操作。]))

  // ---- 右图 ----
  let x0 = 19.5
  let bar(a, b, y, fill, stroke, body, h: 0.8) = {
    rect((x0 + a, y - h), (x0 + b, y + h), fill: fill, stroke: stroke, radius: 0.08)
    content((x0 + (a + b) / 2, y), body)
  }
  let gray = luma(222)
  content((x0 + 10.5, 0), text(weight: "bold", size: 8pt)[超前执行 runahead])
  // 上线
  content((x0, -1.5), anchor: "west", text(weight: "bold")[普通的乱序核])
  bar(3, 13, -2.9, bad.lighten(75%), 0.7pt + bad, sm[缓存缺失，访问内存约 200 个周期])
  bar(13, 19, -2.9, bad.lighten(75%), 0.7pt + bad, sm[后面的 load 又缺失])
  bar(0, 3, -4.3, gray, 0.5pt + luma(150), sm[执行])
  bar(3, 13, -4.3, white, (paint: ink, thickness: 0.6pt, dash: "dashed"), sm[ROB 被填满，流水线停顿])
  bar(13, 19, -4.3, white, (paint: ink, thickness: 0.6pt, dash: "dashed"), sm[继续停顿])
  bar(19, 21, -4.3, gray, 0.5pt + luma(150), sm[执行])
  // 下线
  content((x0, -6.2), anchor: "west", text(weight: "bold", fill: accent)[超前执行])
  bar(3, 13, -7.6, bad.lighten(75%), 0.7pt + bad, sm[缓存缺失，访问内存约 200 个周期])
  bar(0, 3, -9.9, gray, 0.5pt + luma(150), sm[执行])
  bar(3, 13, -9.9, accent.lighten(85%), 0.8pt + accent, sm(fill: accent)[保存检查点，超前执行])
  bar(13, 14.6, -9.9, gray, 0.5pt + luma(150), sm[恢复])
  bar(14.6, 16.4, -9.9, gray, 0.5pt + luma(150), sm[执行])
  for x in (7, 9.5, 12) {
    line((x0 + x, -9.1), (x0 + x, -8.5), stroke: 0.9pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  }
  content((x0 + 6.4, -8.8), anchor: "east", sm(fill: accent)[预取])
  // 节省的时间
  line((x0 + 16.4, -10.9), (x0 + 16.4, -11.5), stroke: 0.6pt + ink)
  line((x0 + 21, -5.4), (x0 + 21, -11.5), stroke: (paint: luma(150), thickness: 0.6pt, dash: "dashed"))
  line((x0 + 16.4, -11.5), (x0 + 21, -11.5), stroke: 0.8pt + ink, mark: (start: "|", end: "|", scale: 0.8))
  content((x0 + 18.7, -12.4), [节省的时间])
  line((x0 + 16.4, -5.4), (x0 + 16.4, -9.3), stroke: (paint: luma(150), thickness: 0.6pt, dash: "dashed"))
})
