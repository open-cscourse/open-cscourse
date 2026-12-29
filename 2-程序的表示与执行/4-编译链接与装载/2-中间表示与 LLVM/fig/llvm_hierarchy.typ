#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let muted = rgb("#60707E")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 顶部：三种等价形态互转
  rect((0.2, 6.25), (4.2, 7.25), radius: 3pt, stroke: 0.75pt + ink, fill: rgb("#F4F6F8"))
  content((2.2, 6.75), [可读文本 IR (.ll)])

  rect((6.3, 6.25), (10.7, 7.25), radius: 3pt, stroke: 0.9pt + accent, fill: soft)
  content((8.5, 6.75), text(weight: "bold", fill: accent)[内存 C++ 对象树])

  rect((12.8, 6.25), (16.8, 7.25), radius: 3pt, stroke: 0.75pt + ink, fill: rgb("#F4F6F8"))
  content((14.8, 6.75), [二进制位码 (.bc)])

  line((4.2, 6.86), (6.3, 6.86), stroke: 0.7pt + accent, mark: (end: ">", size: 0.14))
  line((6.3, 6.58), (4.2, 6.58), stroke: 0.7pt + ink, mark: (end: ">", size: 0.14))
  content((5.25, 7.16), text(size: 7.0pt, fill: muted)[解析 / 打印])

  line((10.7, 6.86), (12.8, 6.86), stroke: 0.7pt + accent, mark: (end: ">", size: 0.14))
  line((12.8, 6.58), (10.7, 6.58), stroke: 0.7pt + ink, mark: (end: ">", size: 0.14))
  content((11.75, 7.16), text(size: 7.0pt, fill: muted)[llvm-as / dis])

  // 左下：四级嵌套容器
  rect((0.2, 0.2), (10.65, 5.75), radius: 4pt, stroke: 0.85pt + ink, fill: rgb("#FAFCFD"))
  content((0.5, 5.40), anchor: "west", text(weight: "bold", fill: ink)[Module (翻译单元：target / 全局变量 / 函数表)])

  rect((0.55, 0.55), (10.3, 4.95), radius: 4pt, stroke: 0.8pt + accent, fill: white)
  content((0.85, 4.60), anchor: "west", text(weight: "bold", fill: accent)[Function (\@sum_step：参数 %n 与基本块链表)])

  rect((0.9, 0.90), (9.95, 4.15), radius: 3pt, stroke: 0.75pt + accent, fill: soft)
  content((1.2, 3.80), anchor: "west", text(weight: "bold", size: 8.0pt)[BasicBlock (%then_blk：单入口单出口指令序列)])

  rect((1.25, 2.55), (9.6, 3.35), radius: 3pt, stroke: 0.7pt + ink, fill: white)
  content((1.5, 2.95), anchor: "west", text(size: 7.3pt, raw("Instruction: %acc.2 = add i32 %acc.1, %step.0")))

  rect((1.25, 1.30), (9.6, 2.10), radius: 3pt, stroke: 0.7pt + bad, fill: rgb("#FFF5F5"))
  content((1.5, 1.70), anchor: "west", text(size: 7.3pt, fill: bad, raw("Terminator:  br label %if_merge  (终结指令)")))

  // 右下：Value - Use - User 双向链
  rect((11.05, 0.2), (16.8, 5.75), radius: 4pt, stroke: 0.8pt + accent, fill: rgb("#FAFEFF"))
  content((13.92, 5.35), text(weight: "bold", fill: accent)[Value / User / Use 引用链])

  rect((11.45, 4.05), (16.4, 4.85), radius: 3pt, stroke: 0.75pt + accent, fill: soft)
  content((13.92, 4.45), [Value: %step.0 (唯一定义)])

  rect((11.95, 2.55), (15.9, 3.35), radius: 3pt, stroke: 0.75pt + bad, fill: rgb("#FFF4F4"))
  content((13.92, 2.95), text(fill: bad)[Use 边 (操作数槽 \#1)])

  rect((11.45, 1.05), (16.4, 1.85), radius: 3pt, stroke: 0.75pt + ink, fill: rgb("#F3F5F7"))
  content((13.92, 1.45), [User: Instruction %acc.2])

  line((13.60, 4.05), (13.60, 3.35), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  line((13.60, 2.55), (13.60, 1.85), stroke: 0.75pt + accent, mark: (end: ">", size: 0.14))
  content((12.40, 3.70), text(size: 7.2pt, fill: accent)[def-use])

  line((14.25, 1.85), (14.25, 2.55), stroke: 0.75pt + bad, mark: (end: ">", size: 0.14))
  line((14.25, 3.35), (14.25, 4.05), stroke: 0.75pt + bad, mark: (end: ">", size: 0.14))
  content((15.35, 2.20), text(size: 7.2pt, fill: bad)[use-def])

  content((13.92, 0.55), text(size: 7.1pt, fill: muted)[O(1) 找定义点，直接遍历使用者])
})
