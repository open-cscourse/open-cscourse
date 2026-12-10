// 五级流水线加入长延迟访存和多线程之后的结构图。
// stage=0：访存缺失缓冲，缺失的线程停止取指，缺失的 lw 后面的指令被作废。
// stage=1：细粒度多线程，两套 PC 和寄存器堆，每周期轮流取指，前递与冒险检测大为简化。
// stage=2：粗粒度多线程，当前线程遇到缺失才切换，前递与冒险检测恢复，但要比较线程编号。
// 用法：typst compile --root <仓库根> --input stage=1 arch.typ arch-1.svg
// 蓝色表示这一步新加的部分，灰色虚线表示这一步去掉的部分。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#canvas(length: 0.58cm, {
  import draw: *
  let col(k) = if k == "a" { accent } else if k == "g" { luma(150) } else { ink }
  let blk(x0, y0, x1, y1, label, k: "n", fill: luma(238), size: 7pt) = {
    rect((x0, y0), (x1, y1), radius: 0.1, fill: if k == "a" { accent.lighten(85%) } else if k == "g" { white } else { fill },
      stroke: (paint: col(k), thickness: 0.8pt, dash: if k == "g" { "dashed" } else { none }))
    content(((x0 + x1) / 2, (y0 + y1) / 2), text(size: size, fill: col(k), label))
  }
  let arr(..pts, k: "n") = line(..pts, stroke: 1pt + col(k), mark: (end: ">", fill: col(k), scale: 0.5))
  let ln(..pts, k: "n") = line(..pts, stroke: 1pt + col(k))
  let tag(p, t, k: "n", anchor: "south", size: 6.5pt) = content(p, anchor: anchor, text(size: size, fill: col(k), t))

  // 五个阶段
  let names = ([取指（IF）], [译码（ID）], [执行（EX）], [访存（MEM）], [写回（WB）])
  for i in range(5) {
    let x = i * 4.2
    rect((x, 0), (x + 3.4, 3.6), radius: 0.15, fill: white, stroke: 0.8pt + luma(120))
    content((x + 1.7, 3.3), text(weight: "bold", size: 7pt, names.at(i)))
  }
  // 四组流水线寄存器
  for i in range(1, 5) {
    let x = i * 4.2 - 0.4
    rect((x - 0.15, 0), (x + 0.15, 3.6), fill: luma(238), stroke: 0.8pt + ink)
    if stage >= 1 and i <= 4 { tag((x, 3.7), [tid], k: "a", size: 6pt) }
  }
  // 取指级
  let two = stage >= 1
  if two {
    blk(0.2, 1.75, 1.5, 2.7, [PC 0])
    blk(0.2, 0.5, 1.5, 1.45, [PC 1], k: "a")
    arr((1.5, 2.2), (1.9, 1.9)); arr((1.5, 0.95), (1.9, 1.2), k: "a")
  } else {
    blk(0.2, 1.2, 1.5, 2.2, [PC])
    arr((1.5, 1.7), (1.9, 1.7))
  }
  blk(1.9, 0.5, 3.2, 2.7, text(size: 6.5pt)[指令\ 存储器])
  // 译码级
  if two {
    blk(4.5, 1.75, 7.1, 2.7, [寄存器堆 0])
    blk(4.5, 0.5, 7.1, 1.45, [寄存器堆 1], k: "a")
  } else {
    blk(4.5, 0.7, 7.1, 2.6, [寄存器堆])
  }
  // 执行级
  blk(8.6, 2.4, 11.6, 3.05, [ALU])
  if stage == 1 {
    blk(8.6, 0.1, 11.6, 1.3, text(size: 6pt)[EX/MEM 前递、\ load-use 检测], k: "g")
    blk(8.6, 1.5, 11.6, 2.2, text(size: 6pt)[MEM/WB 前递])
  } else if stage == 2 {
    blk(8.6, 0.1, 11.6, 2.2, text(size: 6pt)[前递与冒险检测\ 要比较线程编号], k: "a")
  } else {
    blk(8.6, 0.1, 11.6, 2.2, [前递、\ load-use 检测])
  }
  // 访存级
  blk(13.1, 1.5, 15.5, 2.85, text(size: 6.5pt)[数据存储器])
  blk(13.1, 0.3, 15.5, 1.2, text(size: 6pt)[miss 判断])
  // 写回级
  blk(17.3, 1.2, 19.4, 2.4, [写回])

  // 缺失缓冲与停止取指、作废年轻指令。第 0 步里全部是新加的，之后都是已有的。
  let kb = if stage == 0 { "a" } else { "n" }
  blk(11.0, 4.7, 16.0, 5.7, if two { text(size: 6.5pt)[缺失缓冲（每线程一份）] } else { [缺失缓冲] }, k: kb)
  arr((14.3, 3.6), (14.3, 4.7), k: kb)
  tag((14.4, 4.15), [缺失], k: kb, anchor: "west")
  ln((11.0, 5.2), (1.0, 5.2), k: kb)
  arr((1.0, 5.2), (1.0, 3.6), k: kb)
  arr((5.8, 5.2), (5.8, 3.6), k: kb)
  if stage == 2 {
    tag((3.4, 5.25), [缺失时通知切换逻辑，当前线程停止取指], k: "a", anchor: "south-west")
    tag((6.0, 5.25), [], k: kb)
  } else {
    tag((1.2, 5.25), [等待期间不取指], k: kb, anchor: "south-west")
    tag((6.0, 5.25), [数据到达时写寄存器堆], k: kb, anchor: "south-west")
  }
  // 作废：从访存级把信号送回前面三组流水线寄存器和 PC
  ln((14.3, 0), (14.3, -0.9), k: kb)
  ln((14.3, -0.9), (1.0, -0.9), k: kb)
  arr((1.0, -0.9), (1.0, 0), k: kb)
  for x in (3.8, 8.0, 12.2) { arr((x, -0.9), (x, 0), k: kb) }
  tag((7.0, -1.0), [作废发生缺失的线程更年轻的指令，PC 退回 lw 的下一条], k: kb, anchor: "north")

  // 线程选择
  if stage == 1 {
    blk(1.4, 3.95, 3.5, 4.65, text(size: 5.5pt)[周期\ mod 2], k: "a")
    arr((2.5, 3.95), (2.5, 3.6), k: "a")
  }
  if stage == 2 {
    blk(1.5, 3.95, 3.5, 4.65, text(size: 6pt)[当前线程\ cur], k: "a")
    arr((2.5, 3.95), (2.5, 3.6), k: "a")
  }
})
