// 返回地址栈：调用时压入返回地址，返回时弹出，弹出的值就是这条返回指令的目标预测。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  // 左边：调用关系
  rect((0, 0), (9.6, 6.6), radius: 0.15, stroke: 0.8pt + ink, fill: luma(246))
  let lines = ((raw("0x100  call f"), 5.8), (raw("0x104  ……"), 4.9), (raw("f:"), 4.0), (raw("0x200  call g"), 3.1), (raw("0x204  ret"), 2.2), (raw("g:"), 1.3), (raw("0x300  ret"), 0.5))
  for (t, y) in lines { content((0.5, y), anchor: "west", t) }
  // 右边：四个时刻的栈
  let snaps = (
    ([执行 call f], ("0x104",), [压入 0x104], 0),
    ([执行 call g], ("0x104", "0x204"), [压入 0x204], 1),
    ([0x300 的 ret], ("0x104",), [弹出 0x204], 2),
    ([0x204 的 ret], (), [弹出 0x104], 3),
  )
  for (i, (title, items, note, kind)) in snaps.enumerate() {
    let x = 12.2 + i * 4.6
    content((x + 1.6, 6.6), text(weight: "bold", size: 7pt, title))
    for k in range(3) {
      let y = 0.9 + k * 1.1
      rect((x, y), (x + 3.2, y + 1.1), stroke: 0.8pt + luma(170), fill: luma(248))
    }
    for (k, it) in items.enumerate() {
      let y = 0.9 + k * 1.1
      let top = k == items.len() - 1 and kind < 2
      rect((x, y), (x + 3.2, y + 1.1), stroke: (if top { 1.5pt + accent } else { 0.8pt + ink }), fill: if top { accent.lighten(85%) } else { luma(238) })
      content((x + 1.6, y + 0.55), text(size: 6.5pt, fill: if top { accent } else { ink }, raw(it)))
    }
    content((x + 1.6, 0.35), text(size: 6.5pt, fill: accent, note))
  }
  content((12.2, -0.9), anchor: "west", text(size: 6.5pt)[每一幅是这条指令之后栈里的内容，栈顶在上；弹出的值就是这条 ret 的目标预测])
})
