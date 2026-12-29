#import "@preview/cetz:0.5.3"
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_lt = rgb("#E3FAFC")
#let bwd_fill = rgb("#D0EBFF")
#let bwd_stroke = rgb("#1864AB")
#let warn_lt = rgb("#FFF3BF")
#let warn_st = rgb("#E67700")
#let bad_lt = rgb("#FFE3E3")
#let ok_lt = rgb("#E6FCF5")
#let ok_st = rgb("#087F5B")
#let muted = rgb("#64748B")
#let panel_bg = rgb("#F8FAFC")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 左半幅：首尾阶段词表算子失衡与减层配平 (80 层模型切 4 段)
  rect((0.15, 0.25), (8.30, 5.55), fill: panel_bg, stroke: 0.6pt + rgb("#CBD5E1"), radius: 3pt)
  content((4.22, 5.18), text(weight: "bold", size: 8.3pt)[首尾词表负载失衡与减层配平（80 层）])

  content((0.4, 4.58), anchor: "west", text(size: 7.4pt, fill: bad)[均分（各 20 层）：末阶段短板拖慢全局拍钟])
  let y_top = (4.15, 3.72, 3.29, 2.86)
  let bar_x = 1.65
  for s in range(4) {
    let yc = y_top.at(s)
    content((1.52, yc), anchor: "east", text(size: 7.2pt)[阶段 #s])
    rect((bar_x, yc - 0.16), (bar_x + 3.4, yc + 0.16), fill: accent_lt, stroke: 0.7pt + accent)
    content((bar_x + 1.7, yc), text(size: 6.9pt)[20 层块])
  }
  rect((bar_x + 3.4, y_top.at(0) - 0.16), (bar_x + 4.1, y_top.at(0) + 0.16), fill: warn_lt, stroke: 0.7pt + warn_st)
  content((bar_x + 3.75, y_top.at(0)), text(size: 6.5pt, fill: warn_st)[嵌入])
  rect((bar_x + 3.4, y_top.at(3) - 0.16), (bar_x + 5.75, y_top.at(3) + 0.16), fill: bad_lt, stroke: 0.8pt + bad)
  content((bar_x + 4.57, y_top.at(3)), text(size: 6.7pt, fill: bad)[词表投影 + 损失])
  line((bar_x + 5.75, 2.65), (bar_x + 5.75, 4.38), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))

  content((0.4, 2.28), anchor: "west", text(size: 7.4pt, fill: ok_st)[减层配平（19 / 23 / 23 / 15 层）：消除木桶等待])
  let y_bot = (1.85, 1.42, 0.99, 0.56)
  let layers = (19, 23, 23, 15)
  for s in range(4) {
    let yc = y_bot.at(s)
    let lv = layers.at(s)
    let w = lv * 0.17
    content((1.52, yc), anchor: "east", text(size: 7.2pt)[阶段 #s])
    rect((bar_x, yc - 0.16), (bar_x + w, yc + 0.16), fill: ok_lt, stroke: 0.7pt + ok_st)
    content((bar_x + w / 2, yc), text(size: 6.9pt, fill: ok_st)[#lv 层])
  }
  rect((bar_x + 19 * 0.17, y_bot.at(0) - 0.16), (bar_x + 3.92, y_bot.at(0) + 0.16), fill: warn_lt, stroke: 0.7pt + warn_st)
  content((bar_x + 3.58, y_bot.at(0)), text(size: 6.4pt, fill: warn_st)[嵌入])
  rect((bar_x + 15 * 0.17, y_bot.at(3) - 0.16), (bar_x + 3.92, y_bot.at(3) + 0.16), fill: bwd_fill, stroke: 0.7pt + bwd_stroke)
  content((bar_x + 3.235, y_bot.at(3)), text(size: 6.4pt, fill: bwd_stroke)[投影+损失])
  line((bar_x + 3.92, 0.36), (bar_x + 3.92, 2.06), stroke: (paint: ok_st, thickness: 0.85pt, dash: "dashed"))

  // 右半幅：稳态双向点对点收发防死锁
  rect((8.65, 0.25), (16.45, 5.55), fill: panel_bg, stroke: 0.6pt + rgb("#CBD5E1"), radius: 3pt)
  content((12.55, 5.18), text(weight: "bold", size: 8.3pt)[稳态双向点对点通信防死锁])

  rect((8.95, 3.05), (16.15, 4.75), fill: white, stroke: 0.75pt + bad, radius: 2.5pt)
  content((12.55, 4.48), text(size: 7.5pt, fill: bad, weight: "medium")[反例：相邻阶段同时执行阻塞发送])
  rect((9.18, 3.26), (11.35, 4.16), fill: bad_lt, stroke: 0.7pt + bad, radius: 2pt)
  content((10.26, 3.71), text(size: 7.2pt)[阶段 $s$\ 阻塞发激活])
  rect((13.75, 3.26), (15.92, 4.16), fill: bad_lt, stroke: 0.7pt + bad, radius: 2pt)
  content((14.83, 3.71), text(size: 7.2pt)[阶段 $s+1$\ 阻塞发梯度])
  line((11.42, 3.98), (13.68, 3.98), stroke: 0.9pt + bad, mark: (end: ">", fill: bad, scale: 0.42))
  content((12.55, 3.71), text(size: 7.1pt, fill: bad, weight: "bold")[互等死锁])
  line((13.68, 3.44), (11.42, 3.44), stroke: 0.9pt + bad, mark: (end: ">", fill: bad, scale: 0.42))

  rect((8.95, 0.50), (16.15, 2.70), fill: white, stroke: 0.75pt + ok_st, radius: 2.5pt)
  content((12.55, 2.40), text(size: 7.5pt, fill: ok_st, weight: "medium")[正解：奇偶阶段交错或批量异步收发])
  rect((9.18, 0.78), (11.45, 2.02), fill: ok_lt, stroke: 0.7pt + ok_st, radius: 2pt)
  content((10.31, 1.40), text(size: 7.1pt)[偶数阶段 $s$\ 1. 发激活\ 2. 收梯度])
  rect((13.65, 0.78), (15.92, 2.02), fill: accent_lt, stroke: 0.7pt + accent, radius: 2pt)
  content((14.78, 1.40), text(size: 7.1pt)[奇数阶段 $s+1$\ 1. 收激活\ 2. 发梯度])
  line((11.52, 1.66), (13.58, 1.66), stroke: 0.9pt + ok_st, mark: (end: ">", fill: ok_st, scale: 0.42))
  content((12.55, 1.88), text(size: 6.9pt, fill: ok_st)[步 1 配对完成])
  line((13.58, 1.14), (11.52, 1.14), stroke: 0.9pt + accent, mark: (end: ">", fill: accent, scale: 0.42))
  content((12.55, 0.92), text(size: 6.9pt, fill: accent)[步 2 配对完成])
})
