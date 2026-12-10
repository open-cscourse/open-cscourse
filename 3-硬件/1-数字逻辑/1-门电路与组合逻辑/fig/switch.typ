// 晶体管的开关模型：nMOS 在栅极为 1 时导通，pMOS 在栅极为 0 时导通。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  // 一个开关：closed 为真时画成连通，否则画成断开。gate 是栅极上的信号，p 为真表示 pMOS。
  let sw(x, y, g, closed, pmos) = {
    let col = if closed { accent } else { ink }
    wire(col, (x, y), (x + 0.6, y))
    wire(col, (x + 2.0, y), (x + 2.6, y))
    if closed { wire(col, (x + 0.6, y), (x + 2.0, y)) } else { wire(col, (x + 0.6, y), (x + 1.9, y + 0.55)) }
    dot((x + 0.6, y), col); dot((x + 2.0, y), col)
    // 控制它的栅极信号，用一条虚线从上方指向开关
    line((x + 1.3, y + 1.0), (x + 1.3, y + 0.35), stroke: (paint: col, thickness: 0.8pt, dash: "dashed"), mark: (end: ">", fill: col, scale: 0.5))
    lab((x + 1.3, y + 1.1), [栅极#g], col: col, anchor: "south")
    lab((x + 1.3, y - 0.2), if closed { [导通] } else { [断开] }, col: col, anchor: "north")
  }
  lab((-0.2, 0.0), [nMOS], anchor: "east"); lab((-0.2, -2.6), [pMOS], anchor: "east")
  sw(0, 0, [为 0], false, false); sw(3.6, 0, [为 1], true, false)
  sw(0, -2.6, [为 0], true, true); sw(3.6, -2.6, [为 1], false, true)
})
