// 没有地址翻译时，两个程序共用同一块物理内存，因而互相覆盖。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  // 物理内存
  rect((6.6, -0.4), (10.4, 8.4), stroke: 0.8pt + ink)
  content((8.5, 8.9), [*物理内存*])
  let cell(y0, y1, body, new: false) = {
    rect((6.6, y0), (10.4, y1), stroke: 0.8pt + ink, fill: if new { accent.lighten(80%) } else { white })
    content((8.5, (y0 + y1) / 2), align(center, body))
  }
  cell(5.8, 7.2, [0x2000 起\ 程序 B 的代码])
  cell(3.4, 4.8, [0x1000 起\ 程序 A 的代码])
  cell(0.4, 1.8, [0x400\ 同一个字], new: true)
  // 两个程序
  unit(false, (0, 3.0), (4.4, 5.2), [*程序 A*\ #small[addi x1, x0, 111\ sw x1, 0x400(x0)]])
  unit(false, (12.6, 5.0), (17.0, 7.2), [*程序 B*\ #small[addi x2, x0, 222\ sw x2, 0x400(x0)]])
  wire(false, (4.4, 4.3), (6.6, 4.1))
  wire(false, (12.6, 6.5), (10.4, 6.5))
  wire(true, (2.2, 3.0), (2.2, 1.1), (6.6, 1.1))
  wire(true, (14.8, 5.0), (14.8, 1.1), (10.4, 1.1))
  content((4.4, 1.35), anchor: "south", text(size: 6.5pt, fill: accent)[A 写入 111])
  content((10.7, 1.35), anchor: "south-west", text(size: 6.5pt, fill: accent)[B 写入 222，覆盖了 A 的数据])
})
