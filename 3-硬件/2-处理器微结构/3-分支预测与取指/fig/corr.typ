// 分支之间的相关性：两个 if 判断同一个条件，第二个分支的结果与第一个分支的结果总是相同。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#canvas(length: 0.55cm, {
  import draw: *
  // 左边：程序
  rect((0, 0.2), (9.2, 5.8), radius: 0.15, stroke: 0.8pt + ink, fill: luma(246))
  content((0.4, 5.0), anchor: "west", raw("for (每个元素 a) {", lang: "c"))
  content((0.9, 3.9), anchor: "west", raw("if (a < 50) s += 1;", lang: "c"))
  content((9.0, 3.9), anchor: "east", text(size: 6.5pt)[分支一])
  content((0.9, 2.8), anchor: "west", raw("if (a < 50) s += 2;", lang: "c"))
  content((9.0, 2.8), anchor: "east", text(size: 6.5pt, fill: accent)[分支二])
  content((0.9, 1.7), anchor: "west", raw("if (a < 90) s += 4;", lang: "c"))
  content((9.0, 1.7), anchor: "east", text(size: 6.5pt)[分支三])
  content((0.4, 0.7), anchor: "west", raw("}", lang: "c"))
  // 右边：几轮循环里这三个分支的结果，条件成立记为“是”
  let data = ((12, true, true, true), (73, false, false, true), (64, false, false, true), (31, true, true, true), (95, false, false, false), (45, true, true, true))
  let x0 = 12.0
  content((x0 + 2.6, 6.5), text(weight: "bold")[条件是否成立])
  content((x0 - 0.2, 5.4), anchor: "east", text(size: 6.5pt)[元素 a])
  for (j, n) in ([分支一], [分支二], [分支三]).enumerate() {
    content((x0 + 1.4 + j * 2.4, 5.4), text(size: 6.5pt, fill: if j == 1 { accent } else { ink }, n))
  }
  for (i, row) in data.enumerate() {
    let y = 4.6 - i * 0.95
    content((x0 - 0.2, y), anchor: "east", text(size: 6.5pt)[#row.at(0)])
    for j in range(3) {
      let v = row.at(j + 1)
      let hot = j < 2
      let c = if hot { accent } else { ink }
      rect((x0 + 0.6 + j * 2.4, y - 0.38), (x0 + 2.2 + j * 2.4, y + 0.38), radius: 0.08,
        stroke: 0.8pt + c, fill: if hot { accent.lighten(88%) } else { luma(238) })
      content((x0 + 1.4 + j * 2.4, y), text(size: 6.5pt, fill: c, if v { "是" } else { "否" }))
    }
  }
  content((x0 + 2.6, -1.4), text(size: 6.5pt, fill: accent)[分支二的每一格都与同一行的分支一相同])
})
