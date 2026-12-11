// 行缓冲怎样用最小的带宽维持一个滑动窗口：每拍只读进一个新像素，窗口里其余的由缓冲提供。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let g = 0.42
  let x0 = 0.6
  let y0 = 0.8
  let cols = 12
  let rows = 7
  for r in range(rows) {
    for c in range(cols) {
      let y = y0 + (rows - 1 - r) * g
      // 已经读进来、还留在行缓冲里的那一段
      let buffered = r == 2 or r == 3 or (r == 4 and c <= 4)
      let inwin = r >= 2 and r <= 4 and c >= 2 and c <= 4
      rect((x0 + c * g, y), (x0 + c * g + g - 0.04, y + g - 0.04),
        fill: if inwin { accent.lighten(55%) } else if buffered { accent.lighten(80%) }
          else { luma(241) },
        stroke: 0.4pt + if inwin { accent.darken(10%) } else { luma(185) })
    }
  }
  // 这一拍新读进来的那个像素
  let nx = x0 + 4 * g
  let ny = y0 + (rows - 1 - 4) * g
  rect((nx, ny), (nx + g - 0.04, ny + g - 0.04), fill: warn.lighten(55%),
    stroke: 0.9pt + warn)
  line((nx + g / 2, ny - 0.75), (nx + g / 2, ny - 0.1), stroke: 0.9pt + warn, mark: arrow(warn))
  content((nx + g / 2, ny - 0.85), anchor: "north",
    text(size: 5.5pt, fill: warn.darken(10%))[这一拍从存储读进来的\ 唯一一个新像素])
  rect((x0 + 2 * g - 0.06, y0 + 2 * g - 0.06), (x0 + 5 * g - 0.02 + 0.02, y0 + 5 * g - 0.02),
    stroke: 1.2pt + accent)
  content((x0 + 12 * g + 0.2, y0 + 3.5 * g), anchor: "west",
    text(size: 5.5pt)[3 × 3 的窗口，\ 另外八个像素\ 由行缓冲提供])
  content((x0 - 0.15, y0 + 3.5 * g), anchor: "east", text(size: 5.5pt)[特征图])
  content((x0 + 8 * g, y0 + 4.5 * g + 0.08), anchor: "south",
    text(size: 5.5pt, fill: accent.darken(20%))[行缓冲里留着的两行多])
})
