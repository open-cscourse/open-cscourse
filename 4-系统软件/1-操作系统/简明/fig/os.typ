// 操作系统：一道门和几张表。stage 0 门，1 三张表，2 分时，3 页表，4 文件，5 虚拟化与容器。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let mk(c) = (end: ">", fill: c, scale: 0.65)
#let bx(a, b, label, fl: white, sc: ink, sz: 9pt, w: 1.2pt, bold: false) = {
  import draw: *
  rect(a, b, fill: fl, stroke: w + sc, radius: 0.1)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: sz, fill: sc, weight: if bold { "bold" } else { "regular" }, label))
}
#let arr(..p, c: ink, w: 1.2pt, both: false, dash: none) = {
  import draw: *
  line(..p, stroke: (paint: c, thickness: w, dash: dash), mark: if both { (start: ">", end: ">", fill: c, scale: 0.65) } else { mk(c) })
}
#let light = accent.lighten(88%)
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 进程在上，内核在中，硬件在下
    for (i, n) in ([进程 A], [进程 B], [进程 C]).enumerate() {
      bx((i * 4.6, 7.2), (i * 4.6 + 3.8, 8.6), n)
    }
    line((-0.6, 6.4), (13.6, 6.4), stroke: (paint: bad, thickness: 1.4pt, dash: "dashed"))
    content((7.0, 6.75), text(size: 7.5pt, fill: bad)[特权级边界：上面是用户态，下面是内核态])
    rect((-0.6, 2.2), (13.6, 5.8), radius: 0.2, stroke: 1.4pt + accent, fill: light)
    content((0.1, 5.4), anchor: "west", text(fill: accent, weight: "bold")[操作系统内核])
    for (i, n) in ([调度], [内存管理], [文件系统], [设备驱动]).enumerate() {
      bx((i * 3.25 + 0.1, 2.6), (i * 3.25 + 3.0, 4.2), n, sc: accent)
    }
    rect((-0.6, -0.6), (13.6, 1.4), radius: 0.2, stroke: 1.4pt + ink, fill: luma(240))
    content((7, 0.4), [处理器核、物理内存、磁盘、网卡、时钟])
    arr((1.9, 7.2), (1.9, 5.8), c: accent)
    content((1.7, 6.8), anchor: "east", text(size: 7.5pt, fill: accent)[系统调用])
    arr((7.5, 1.4), (7.5, 2.2), c: ink)
    content((7.7, 1.8), anchor: "west", text(size: 7.5pt)[中断])
    arr((11.3, 1.4), (11.3, 2.2), c: ink)
    content((11.5, 1.8), anchor: "west", text(size: 7.5pt)[异常、缺页])
    arr((12.4, 5.8), (12.4, 7.2), c: accent, dash: "dashed")
    content((12.6, 6.0), anchor: "west", text(size: 7.5pt, fill: accent)[返回])
  } else if stage == 1 {
    let cols = ([寄存器现场], [页表], [描述符表])
    let res = ([处理器核], [物理内存], [文件、管道、套接字])
    let det = ([pc 与各寄存器], [根页表的位置], [fd 0、1、2、3……])
    let how = ([切换时装入], [硬件逐级翻译], [编号指向对象])
    for (j, n) in cols.enumerate() {
      let x = j * 5.0
      content((x + 2.0, 6.6), text(fill: accent, weight: "bold", n))
      bx((x, 4.6), (x + 4.0, 5.9), [进程 A：#det.at(j)], sc: accent, fl: light, sz: 7.5pt)
      bx((x, 2.9), (x + 4.0, 4.2), [进程 B：#det.at(j)], sc: accent, fl: light, sz: 7.5pt)
      arr((x + 2.0, 2.9), (x + 2.0, 1.6), c: accent)
      content((x + 2.2, 2.25), anchor: "west", text(size: 7.5pt, fill: accent, how.at(j)))
      bx((x, 0.2), (x + 4.0, 1.5), res.at(j))
    }
    content((7.0, 7.4), text(size: 9pt)[内核为每个进程各保存一份，三份合起来就是这个进程“独占的一台机器”])
  } else if stage == 2 {
    let blocks = (("A", 0, 4, false), ("", 4, 4.35, true), ("B", 4.35, 8.35, false), ("", 8.35, 8.7, true),
                  ("A", 8.7, 12.7, false), ("", 12.7, 13.05, true), ("B", 13.05, 17.05, false))
    for (n, x0, x1, k) in blocks {
      if k { rect((x0, 0), (x1, 1.2), fill: ink, stroke: none) }
      else {
        rect((x0, 0), (x1, 1.2), fill: light, stroke: 1.2pt + accent)
        content(((x0 + x1) / 2, 0.6), text(fill: accent, weight: "bold", [进程 #n 运行]))
      }
    }
    for x in (4.18, 8.53, 12.88) {
      arr((x, 2.8), (x, 1.3), c: bad)
    }
    content((4.18, 3.15), text(size: 7.5pt, fill: bad)[时钟中断])
    content((8.53, 3.15), text(size: 7.5pt, fill: bad)[时钟中断])
    content((12.88, 3.15), text(size: 7.5pt, fill: bad)[时钟中断])
    line((0, -0.4), (17.05, -0.4), stroke: 0.8pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
    content((17.05, -0.8), anchor: "north-east", text(size: 7.5pt)[时间])
    content((6.0, -2.0), anchor: "north", text(size: 7.5pt)[黑色细条是内核保存 A 的现场、装入 B 的现场，约几微秒])
    content((2.0, -1.45), anchor: "north", text(size: 7.5pt)[一个时间片约几毫秒])
    line((0, -1.1), (4, -1.1), stroke: 0.8pt + ink, mark: (start: "|", end: "|", scale: 0.5))
  } else if stage == 3 {
    // 虚拟地址切分成五段
    let f = (("9 位", [一级索引]), ("9 位", [二级索引]), ("9 位", [三级索引]), ("9 位", [四级索引]), ("12 位", [页内偏移]))
    let xs = (0, 3.2, 6.4, 9.6, 12.8)
    let ws = (3.0, 3.0, 3.0, 3.0, 3.8)
    content((-0.1, 6.55), anchor: "east", [虚拟地址])
    for (i, (b, n)) in f.enumerate() {
      let hi = i < 4
      rect((xs.at(i), 6.0), (xs.at(i) + ws.at(i), 7.1), radius: 0.1, stroke: 1.2pt + if hi { accent } else { ink }, fill: if hi { light } else { luma(240) })
      content((xs.at(i) + ws.at(i) / 2, 6.78), text(size: 8pt, b))
      content((xs.at(i) + ws.at(i) / 2, 6.3), text(size: 7.5pt, n))
    }
    // 页表链
    bx((-0.1, 1.9), (2.1, 3.3), [根页表 \ (satp 或 CR3 指向)], sz: 7.5pt, sc: accent)
    for i in range(1, 4) {
      bx((xs.at(i) - 0.1 + 0.3 * 0, 1.9), (xs.at(i) + 2.3, 3.3), [第 #(i + 1) 级页表], sz: 7.5pt, sc: accent)
    }
    bx((12.8, 1.9), (16.6, 3.3), [物理页帧 + 偏移], sz: 8pt, sc: ink, fl: luma(240))
    arr((2.1, 2.6), (3.1, 2.6), c: accent)
    arr((5.4, 2.6), (6.3, 2.6), c: accent)
    arr((8.6, 2.6), (9.5, 2.6), c: accent)
    arr((11.8, 2.6), (12.7, 2.6), c: accent)
    for (i, x) in ((0, 1.0), (1, 4.3), (2, 7.5), (3, 10.7)) {
      arr((xs.at(i) + 1.5, 6.0), (x, 3.3), c: accent, dash: "dotted")
    }
    arr((14.7, 6.0), (14.7, 3.3), c: ink, dash: "dotted")
    content((8.4, 4.9), text(size: 7.5pt, fill: accent)[每一级用 9 位当下标，取出下一级页表的位置])
    rect((-0.1, 0.1), (16.6, 1.2), radius: 0.1, stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"))
    content((8.25, 0.65), text(size: 8pt, fill: bad)[TLB 命中时跳过这四次访存；某一级的表项标明“不在内存”则触发缺页])
  } else if stage == 4 {
    content((1.0, 8.0), text(fill: accent, weight: "bold")[描述符表])
    content((5.6, 8.0), text(fill: accent, weight: "bold")[打开文件表])
    content((14.3, 8.0), text(fill: accent, weight: "bold")[数据块])
    // 描述符表
    bx((-0.4, 5.0), (2.4, 7.4), [], sc: ink)
    content((1.0, 7.0), text(size: 7.5pt)[进程 A])
    for (i, y) in ((0, 6.3), (1, 5.6)) {
      content((1.0, y), text(size: 7.5pt)[fd #(i + 3)])
    }
    bx((-0.4, 1.2), (2.4, 3.6), [], sc: ink)
    content((1.0, 3.2), text(size: 7.5pt)[进程 B（子进程）])
    for (i, y) in ((0, 2.5), (1, 1.8)) {
      content((1.0, y), text(size: 7.5pt)[fd #(i + 3)])
    }
    // 打开文件表
    bx((4.2, 5.8), (7.2, 7.2), [偏移 100 \ 只读], sz: 7.5pt, sc: accent, fl: light)
    bx((4.2, 1.4), (7.2, 2.8), [偏移 0 \ 读写], sz: 7.5pt, sc: accent, fl: light)
    arr((2.4, 6.3), (4.2, 6.5), c: accent)
    arr((2.4, 2.5), (4.2, 6.2), c: accent)
    arr((2.4, 1.8), (4.2, 2.1), c: accent)
    // inode
    bx((8.6, 2.0), (11.6, 6.6), [], sc: ink)
    content((10.1, 6.2), text(size: 7.5pt)[inode 17])
    content((10.1, 5.4), text(size: 7.5pt)[大小、权限、时间])
    content((10.1, 4.2), text(size: 7.5pt)[12 个直接块])
    content((10.1, 3.4), text(size: 7.5pt)[一级、二级、 \ 三级间接块])
    arr((7.2, 6.5), (8.6, 5.9), c: accent)
    arr((7.2, 2.1), (8.6, 3.0), c: accent)
    for i in range(4) { let y = 6.2 - i * 1.3
      bx((13.2, y - 0.5), (15.4, y + 0.5), [块], sz: 7.5pt, sc: ink, fl: luma(240))
    }
    arr((11.6, 4.2), (13.2, 5.7), c: ink)
    arr((11.6, 4.0), (13.2, 3.1), c: ink)
    // 目录
    bx((8.6, 8.7), (14.6, 10.2), [], sc: ink)
    content((11.6, 9.8), text(size: 7.5pt)[目录也是文件：名字到 inode 号的表])
    content((11.6, 9.15), text(size: 7.5pt)[a.txt → 17　　b.txt → 17（硬链接）])
    arr((10.1, 8.7), (10.1, 6.6), c: ink)
  } else if stage == 5 {
    // 左：虚拟机；右：容器
    content((4.0, 8.9), text(fill: accent, weight: "bold")[虚拟机])
    for (i, x) in (0, 4.4).enumerate() {
      bx((x - 0.3, 5.9), (x + 3.7, 7.2), [应用], sz: 8pt)
      bx((x - 0.3, 4.4), (x + 3.7, 5.7), [自己的内核], sz: 8pt, sc: accent, fl: light)
    }
    bx((-0.3, 2.4), (8.1, 3.8), [虚拟机监控器], sc: accent, w: 1.6pt, bold: true, fl: light)
    bx((-0.3, 0.2), (8.1, 1.6), [硬件], fl: luma(240))
    content((3.9, 8.2), text(size: 7.5pt)[每台虚拟机里是完整的内核])
    line((9.4, 0), (9.4, 9.2), stroke: (paint: luma(180), dash: "dashed"))
    content((14.0, 8.9), text(fill: accent, weight: "bold")[容器])
    for (i, x) in (10.0, 14.1).enumerate() {
      rect((x, 4.4), (x + 3.7, 7.5), radius: 0.15, stroke: (paint: accent, thickness: 1.2pt, dash: "dashed"))
      content((x + 1.85, 7.1), text(size: 7.5pt, fill: accent)[命名空间与控制组])
      bx((x + 0.3, 4.8), (x + 3.4, 6.2), [应用], sz: 8pt)
    }
    bx((9.7, 2.4), (18.1, 3.8), [同一个内核], sc: accent, w: 1.6pt, bold: true, fl: light)
    bx((9.7, 0.2), (18.1, 1.6), [硬件], fl: luma(240))
    content((13.9, 8.2), text(size: 7.5pt)[所有容器共用一个内核])
  }
})
