// 取指前端的逐步演变。用法：typst compile --root <仓库根> --input stage=1 front.typ front-1.svg
// stage 0  每条指令带着前端预测的下一个地址，执行级核对，错了就冲刷
//       1  译码级加入预测器和 pc+imm 加法器       2  取指级加入分支目标缓冲 BTB
//       3  译码级加入返回地址栈 RAS
// 每一步新加的部件和连线画成蓝色，黑色是前面几步已有的部分，灰底的是状态元件。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#let stage = int(sys.inputs.at("stage", default: "3"))

#let has(f) = stage >= f
#let col(f) = if f == stage { accent } else { ink }
#let st(f) = if f == stage { 1.5pt + accent } else { 0.8pt + ink }
#let statefill = luma(235)

#canvas(length: 0.5cm, {
  import draw: *
  let wire(f, ..pts, arrow: true, dash: none) = if has(f) {
    line(..pts, stroke: (paint: col(f), thickness: if f == stage { 1.5pt } else { 0.8pt }, dash: dash),
      mark: if arrow { (end: ">", fill: col(f), scale: 0.6) } else { none })
  }
  let dot(f, p) = if has(f) { circle(p, radius: 0.12, fill: col(f), stroke: none) }
  let unit(f, a, b, body, state: false) = if has(f) {
    rect(a, b, radius: 0.15, stroke: st(f),
      fill: if state { statefill } else if f == stage { accent.lighten(88%) } else { white })
    content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), align(center, body))
  }
  let lbl(f, p, body, anchor: "south") = if has(f) {
    content(p, text(size: 6.5pt, fill: col(f), body), anchor: anchor, padding: 0.08)
  }

  let ty = if stage == 0 { 11.8 } else { 16.6 }
  for (x, name) in ((5.5, [取指 IF]), (19, [译码 ID]), (30, [执行 EX])) {
    content((x, ty), text(size: 8pt, weight: "bold", fill: luma(110), name))
  }

  // ===== 取指级 =====
  unit(-1, (0, 3.8), (0.9, 9.2), [], state: false)
  content((0.45, 6.5), text(size: 6.5pt)[选择])
  unit(-1, (2, 6), (4.4, 8), [*PC*], state: true)
  wire(-1, (0.9, 7), (2, 7))
  wire(-1, (4.4, 7), (6.2, 7))
  unit(-1, (6.2, 5.5), (11, 8.5), [指令存储器])
  wire(-1, (11, 7), (12.2, 7))
  unit(-1, (12.2, 5), (13.2, 9), [], state: true)
  content((12.7, 4.4), text(size: 6.5pt)[IF/ID])
  // pc+4 回到选择器
  dot(-1, (5.2, 7)); wire(-1, (5.2, 7), (5.2, 10.5), (-1.0, 10.5), (-1.0, 8.6), (0, 8.6))
  lbl(-1, (2.0, 10.5), [pc+4])
  // ===== 译码级 =====
  wire(-1, (13.2, 7), (14.8, 7))
  unit(-1, (14.8, 5.5), (23.5, 8.5), [译码\ #text(size: 6.5pt)[读寄存器，生成立即数]])
  wire(-1, (23.5, 7), (24.7, 7))
  unit(-1, (24.7, 5), (25.7, 9), [], state: true)
  content((25.2, 4.4), text(size: 6.5pt)[ID/EX])
  // ===== 执行级 =====
  wire(-1, (25.7, 7), (27.3, 7))
  unit(-1, (27.3, 5.5), (32.3, 8.5), [执行\ #text(size: 6.5pt)[算出下一个地址 next]])
  wire(0, (32.3, 7), (33.9, 7))
  unit(0, (33.9, 5.8), (39.2, 8.2), [next 与 pnext\ #text(size: 6.5pt)[是否相同]])
  // 预测的下一个地址 pnext 一路带到执行级
  wire(0, (25.2, 9), (25.2, 10.3), (36.5, 10.3), (36.5, 8.2))
  lbl(0, (30.5, 10.3), [pnext：前端为这条指令预测的下一个地址])
  // 预测错了，用 next 改写 PC，并冲刷
  dot(-1, (29.8, 5.5)); wire(-1, (29.8, 5.5), (29.8, 1.6), (-1.8, 1.6), (-1.8, 4.2), (0, 4.2))
  lbl(0, (14, 1.6), [不相同时：PC 改为 next，并冲刷 IF/ID 与 ID/EX], anchor: "north")
  // ===== 第 1 步：译码级的预测器 =====
  unit(1, (14.8, 11.4), (19.2, 13.4), [预测器\ #text(size: 6.5pt)[predict]])
  wire(1, (12.7, 9), (12.7, 12.4), (14.8, 12.4))
  lbl(1, (13.7, 12.4), [pc], anchor: "south-east")
  wire(1, (17, 11.4), (17, 8.5))
  lbl(1, (17.1, 9.9), [预测跳转？], anchor: "west")
  // 译码级发现要改变取指方向：回到选择器
  wire(1, (17.5, 5.5), (17.5, 3.2), (-1.0, 3.2), (-1.0, 4.9), (0, 4.9))
  lbl(1, (8.5, 3.2), [译码级改变取指方向：目标为 pc+imm 或 pc+4])
  // 执行级确认后训练预测器
  wire(1, (38, 8.2), (38, 15.4), (17, 15.4), (17, 13.4))
  dot(1, (38, 8.2))
  lbl(1, (28, 15.4), [分支确认之后：update(pc, 是否跳转)])
  // ===== 第 2 步：取指级的 BTB =====
  unit(2, (6.2, 11.6), (11, 13.6), [BTB\ #text(size: 6.5pt)[以 pc 查找]])
  wire(2, (5.2, 12.0), (6.2, 12.0)); dot(2, (5.2, 10.5)); wire(2, (5.2, 10.5), (5.2, 12.0), arrow: false)
  wire(2, (6.2, 13.2), (-1.8, 13.2), (-1.8, 7.9), (0, 7.9))
  lbl(2, (2.2, 13.2), [命中：目标])
  wire(2, (38, 15.4), (8.6, 15.4), (8.6, 13.6))
  dot(2, (38, 15.4))
  // ===== 第 3 步：译码级的 RAS =====
  unit(3, (20.1, 11.4), (23.5, 13.4), [RAS\ #text(size: 6.5pt)[栈]])
  wire(3, (21.8, 8.5), (21.8, 11.4))
  wire(3, (21.8, 11.4), (21.8, 8.5))
  lbl(3, (22.0, 9.9), [压入、弹出], anchor: "west")
})
