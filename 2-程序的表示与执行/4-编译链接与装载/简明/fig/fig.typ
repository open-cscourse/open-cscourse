// 名字一步步变成数。stage 0 流水线，1 中间表示，2 目标文件，3 链接，4 动态链接，5 装载。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let mk = (end: ">", fill: ink, scale: 0.7)
#let mka = (end: ">", fill: accent, scale: 0.7)
#let mkb = (end: ">", fill: bad, scale: 0.7)
#let mono(t, size: 8pt) = text(size: size, font: ("Fira Mono", "Noto Sans CJK SC"))[#t]
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 两行三列，每个方框是一种形态，箭头上标出做这一步的工具
    let bx(x, y, t, sub, fill) = {
      rect((x, y), (x + 3.6, y + 1.5), radius: 0.12, fill: fill, stroke: 1.3pt + ink)
      content((x + 1.8, y + 1.0), text(weight: "bold")[#t])
      content((x + 1.8, y + 0.45), text(size: 7.5pt)[#sub])
    }
    let g = luma(240)
    let a = accent.lighten(85%)
    bx(0, 3.6, [源代码], [变量名、函数名、类型], g)
    bx(5.8, 3.6, [中间表示], [与机器无关的指令], g)
    bx(11.6, 3.6, [汇编], [寄存器名与符号], g)
    bx(11.6, 0, [目标文件], [机器码，部分地址未定], white)
    bx(5.8, 0, [可执行文件], [地址已确定], a)
    bx(0, 0, [进程], [映射进虚拟地址空间], a)
    let arr(p, q, t, side) = {
      line(p, q, stroke: 1.3pt + ink, mark: mk)
    }
    line((3.6, 4.35), (5.8, 4.35), stroke: 1.3pt + ink, mark: mk)
    line((9.4, 4.35), (11.6, 4.35), stroke: 1.3pt + ink, mark: mk)
    line((13.4, 3.6), (13.4, 1.5), stroke: 1.3pt + ink, mark: mk)
    line((11.6, 0.75), (9.4, 0.75), stroke: 1.3pt + ink, mark: mk)
    line((5.8, 0.75), (3.6, 0.75), stroke: 1.3pt + ink, mark: mk)
    content((4.7, 5.0), text(size: 7.5pt, fill: accent)[编译前端])
    content((10.5, 5.0), text(size: 7.5pt, fill: accent)[优化与后端])
    content((13.4, 2.55), anchor: "west", text(size: 7.5pt, fill: accent)[ 汇编器])
    content((10.5, 1.4), text(size: 7.5pt, fill: accent)[链接器])
    content((4.7, 1.4), text(size: 7.5pt, fill: accent)[装载器])
    content((7.8, 6.0), text(size: 8pt)[蓝色的两种形态里，所有的地址都已经确定])
  } else if stage == 1 {
    let L(x, y, t) = content((x, y), anchor: "west", mono(t))
    content((0.5, 6.3), anchor: "west", text(size: 8pt, weight: "bold")[原来的代码])
    content((8.2, 6.3), anchor: "west", text(size: 8pt, weight: "bold", fill: accent)[每个名字只赋值一次])
    L(0.5, 5.3, "x = a + b"); L(0.5, 4.6, "x = x * 2"); L(0.5, 3.9, "y = x + 1")
    L(8.2, 5.3, "x1 = a + b"); L(8.2, 4.6, "x2 = x1 * 2"); L(8.2, 3.9, "y1 = x2 + 1")
    line((5.2, 4.6), (7.6, 4.6), stroke: 1.3pt + accent, mark: mka)
    L(0.5, 2.0, "if c: x = 1"); L(0.5, 1.3, "else:   x = 2"); L(0.5, 0.6, "y = x + 1")
    L(8.2, 2.3, "x1 = 1"); L(8.2, 1.6, "x2 = 2"); L(8.2, 0.9, "x3 = φ(x1, x2)"); L(8.2, 0.2, "y1 = x3 + 1")
    line((5.2, 1.3), (7.6, 1.3), stroke: 1.3pt + accent, mark: mka)
    content((12.4, 0.9), anchor: "west", text(size: 8pt, fill: accent)[φ 在汇合处 \ 选择走来的那一路])
    line((0.3, 3.1), (15.5, 3.1), stroke: (paint: luma(200), thickness: 0.8pt, dash: "dashed"))
  } else if stage == 2 {
    // main.o：机器码里留着空位，重定位表说明空位要填什么
    rect((0, 0), (8.4, 5.4), radius: 0.12, stroke: 1.3pt + ink, fill: luma(245))
    content((4.2, 5.0), text(weight: "bold")[#mono("main.o", size: 9pt) 的 #mono(".text", size: 9pt)])
    let row(y, off, bytes, desc, hole) = {
      content((0.3, y), anchor: "west", mono(off, size: 7.5pt))
      content((1.4, y), anchor: "west", mono(desc, size: 7.5pt))
      rect((4.6, y - 0.3), (8.2, y + 0.3), fill: if hole { bad.lighten(85%) } else { white }, stroke: 0.8pt + if hole { bad } else { ink })
      content((6.4, y), mono(bytes, size: 7.5pt))
    }
    row(4.1, "0x0", "48 83 ec 08", "sub rsp, 8", false)
    row(3.2, "0x4", "be 03 00 00 00", "mov esi, 3", false)
    row(2.3, "0x9", "bf 00 00 00 00", "mov edi, data", true)
    row(1.4, "0xe", "e8 00 00 00 00", "call sum", true)
    row(0.5, "0x13", "48 83 c4 08 c3", "add; ret", false)
    rect((10.8, 3.1), (17.4, 5.4), radius: 0.12, stroke: 1.3pt + accent, fill: accent.lighten(92%))
    content((14.1, 5.0), text(fill: accent, weight: "bold")[符号表])
    content((11.1, 4.3), anchor: "west", mono("main   定义，.text 偏移 0"))
    content((11.1, 3.8), anchor: "west", mono("data   定义，.data 偏移 0"))
    content((11.1, 3.3), anchor: "west", text(fill: bad)[#mono("sum    未定义，由别处提供")])
    rect((10.8, 0), (17.4, 2.6), radius: 0.12, stroke: 1.3pt + bad, fill: bad.lighten(92%))
    content((14.1, 2.2), text(fill: bad, weight: "bold")[重定位表])
    content((11.1, 1.5), anchor: "west", mono("偏移 0xa  填入 data 的地址"))
    content((11.1, 0.8), anchor: "west", mono("偏移 0xf  填入 sum 的相对位置"))
    line((10.8, 1.5), (8.3, 2.3), stroke: (paint: bad, thickness: 1pt, dash: "dashed"), mark: mkb)
    line((10.8, 0.8), (8.3, 1.4), stroke: (paint: bad, thickness: 1pt, dash: "dashed"), mark: mkb)
  } else if stage == 3 {
    // 链接：合并同类的节，分配地址，把空位填上
    let bx(x, y, w, h, t, fill: white, c: ink) = {
      rect((x, y), (x + w, y + h), radius: 0.1, fill: fill, stroke: 1.2pt + c)
      content((x + w / 2, y + h / 2), text(size: 8pt)[#t])
    }
    content((1.8, 6.2), text(weight: "bold")[目标文件])
    bx(0, 4.6, 3.6, 1.0, mono("main.o  .text"))
    bx(0, 3.4, 3.6, 1.0, mono("sum.o   .text"))
    bx(0, 1.0, 3.6, 1.0, mono("main.o  .data"))
    content((8.5, 6.2), text(weight: "bold")[可执行文件])
    bx(6.0, 4.6, 5.5, 1.0, mono(".text  main  0x401106"), fill: accent.lighten(85%), c: accent)
    bx(6.0, 3.4, 5.5, 1.0, mono(".text  sum   0x401120"), fill: accent.lighten(85%), c: accent)
    bx(6.0, 1.0, 5.5, 1.0, mono(".data  data  0x404010"), fill: accent.lighten(85%), c: accent)
    line((3.7, 5.1), (5.9, 5.1), stroke: 1.2pt + ink, mark: mk)
    line((3.7, 3.9), (5.9, 3.9), stroke: 1.2pt + ink, mark: mk)
    line((3.7, 1.5), (5.9, 1.5), stroke: 1.2pt + ink, mark: mk)
    content((13.2, 5.1), anchor: "west", text(size: 8pt, fill: bad)[把空位填上：\ #mono("bf 10 40 40 00") \ #mono("e8 07 00 00 00")])
    line((11.6, 5.1), (13.1, 5.1), stroke: 1pt + bad, mark: mkb)
    content((8.8, 0.2), text(size: 8pt)[同类的节合并在一起，每一块得到最终的地址，重定位表里的空位随之回填])
  } else if stage == 4 {
    let bx(x, y, w, h, t, fill: white, c: ink) = {
      rect((x, y), (x + w, y + h), radius: 0.1, fill: fill, stroke: 1.2pt + c)
      content((x + w / 2, y + h / 2), text(size: 8pt)[#t])
    }
    content((2.0, 5.6), text(weight: "bold")[可执行文件])
    bx(0, 4.0, 4, 1.0, mono("call puts@plt"))
    bx(0, 2.4, 4, 1.0, mono("PLT：jmp *GOT[3]"), fill: luma(240))
    bx(0, 0.8, 4, 1.0, mono("GOT[3]"), fill: luma(240))
    content((10.5, 5.6), text(weight: "bold")[共享库与动态链接器])
    bx(7.5, 4.0, 6, 1.0, mono("libc.so：puts"), fill: accent.lighten(85%), c: accent)
    bx(7.5, 0.8, 6, 1.0, mono("ld.so  解析符号"), fill: luma(240))
    line((2, 4.0), (2, 3.4), stroke: 1.2pt + ink, mark: mk)
    line((2, 2.4), (2, 1.8), stroke: 1.2pt + ink, mark: mk)
    line((4.0, 1.3), (7.5, 1.3), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"), mark: mkb)
    content((5.75, 1.7), text(size: 7.5pt, fill: bad)[第一次])
    line((4.0, 1.9), (4.5, 1.9), (4.5, 4.5), (7.5, 4.5), stroke: 1.3pt + accent, mark: mka)
    content((4.7, 3.2), anchor: "west", text(size: 7.5pt, fill: accent)[以后直接 \ 跳到 libc])
    content((10.5, 0.2), text(size: 7.5pt, fill: bad)[第一次由 ld.so 找到 puts，把地址写回 GOT])
  } else if stage == 5 {
    // 文件里的段被映射到进程的地址空间
    content((2.0, 8.6), text(weight: "bold")[可执行文件])
    let fb(y0, y1, t, fill) = {
      rect((0, y0), (4, y1), fill: fill, stroke: 1.2pt + ink)
      content((2, (y0 + y1) / 2), text(size: 8pt)[#t])
    }
    fb(2.0, 2.8, [ELF 头与程序头], luma(235))
    fb(2.8, 4.8, [只读段：代码与常量], luma(215))
    fb(4.8, 6.8, [可写段：已初始化的数据], luma(215))
    fb(6.8, 7.8, [节头表等，不装载], luma(235))
    content((2, 8.2), text(size: 7.5pt)[文件偏移向上增大])
    content((11.0, 8.6), text(weight: "bold")[进程的地址空间])
    let ab(y0, y1, t, fill, c: ink) = {
      rect((7.5, y0), (13.5, y1), fill: fill, stroke: 1.2pt + c)
      content((10.5, (y0 + y1) / 2), text(size: 8pt)[#t])
    }
    ab(7.4, 8.2, [栈，由内核准备参数], accent.lighten(80%))
    ab(6.0, 7.2, [共享库的映射 #mono("libc.so")], luma(215))
    ab(4.8, 5.8, [堆，#mono(".bss") 清零], accent.lighten(80%))
    ab(3.4, 4.6, [数据段], luma(215))
    ab(2.0, 3.2, [代码段，PC 设为入口], luma(215))
    line((4.1, 3.8), (7.4, 2.6), stroke: 1.2pt + accent, mark: mka)
    line((4.1, 5.8), (7.4, 4.0), stroke: 1.2pt + accent, mark: mka)
    content((5.0, 3.55), anchor: "west", text(size: 7.5pt, fill: accent)[映射])
    content((10.5, 1.2), text(size: 8pt)[文件只在缺页时才被真正读进来])
  }
})
