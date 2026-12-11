// 存储层次：访存是圈上最慢的一段。stage 0 圈与层次的阶梯，1 缓存的查找，2 缺失的重叠，3 一致性，4 存储缓冲，5 地址翻译。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let arrow = (end: ">", fill: ink, scale: 0.7)
#let aarrow = (end: ">", fill: accent, scale: 0.7)
#let barrow = (end: ">", fill: bad, scale: 0.7)
#let P(r, a) = (r * calc.cos(a * 1deg), r * calc.sin(a * 1deg))
#let add(p, q) = (p.at(0) + q.at(0), p.at(1) + q.at(1))
#let box(a, b, label, bg: white, st: 1.2pt + ink, size: 8.5pt, weight: "regular", fg: ink) = {
  import draw: *
  rect(a, b, radius: 0.12, fill: bg, stroke: st)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: size, weight: weight, fill: fg, label))
}

#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 右边是圈，左边是访存要面对的层次
    let c = (16.8, 0)
    let R = 2.3
    let names = ([取指], [译码], [执行], [访存], [写回])
    for k in range(5) {
      let a0 = 90 - 72 * k - 3
      let a1 = 90 - 72 * (k + 1) + 3
      arc(add(c, P(R, a0)), start: a0 * 1deg, stop: a1 * 1deg, radius: R, stroke: 1.6pt + ink, mark: arrow)
    }
    for (k, n) in names.enumerate() {
      let a = 90 - 72 * k - 36
      content(add(c, P(R + 0.7, a)), text(size: 9pt, n, fill: if k == 3 { bad } else { ink }, weight: if k == 3 { "bold" } else { "regular" }))
    }
    rect(add(c, (-0.55, R - 0.32)), add(c, (0.55, R + 0.32)), fill: white, stroke: 1.2pt + ink, radius: 0.06)
    content(add(c, (0, R)), text(size: 9pt, weight: "bold")[PC])
    // 层次的阶梯
    let rows = (
      ([L1 缓存], [32 KiB], [约 5 个周期，2 ns]),
      ([L2 缓存], [256 KiB], [约 13 个周期，6 ns]),
      ([L3 缓存], [数 MiB 到数十 MiB], [几十个周期]),
      ([内存], [数 GiB 到数 TiB], [两百多个周期，约 100 ns]),
      ([固态硬盘], [数百 GB 到数 TB], [约 100 µs]),
      ([磁盘], [数 TB], [数 ms]),
    )
    content((1.1, 3.5), text(size: 8pt)[层次])
    content((4.6, 3.5), text(size: 8pt)[容量])
    content((9.0, 3.5), text(size: 8pt)[延迟])
    for (i, (n, cap, lat)) in rows.enumerate() {
      let y = 2.6 - i * 1.05
      let f = accent.lighten(90% - i * 10%)
      rect((-0.3, y - 0.45), (11.6, y + 0.45), fill: f, stroke: none)
      content((1.1, y), text(size: 8.5pt, weight: "bold", n))
      content((4.6, y), text(size: 8.5pt, cap))
      content((9.0, y), text(size: 8.5pt, lat))
    }
    line((-0.3, 3.1), (11.6, 3.1), stroke: 0.8pt + ink)
    // 访存指向这些层次
    line((c.at(0) - 3.4, -0.93), (11.9, -0.8), stroke: 1.4pt + bad, mark: barrow)
    content((c.at(0) - 1.7, -3.4), anchor: "north", text(size: 8pt, fill: bad)[缺失时，圈在这里空转])
    content((c.at(0) - 1.7, -4.0), anchor: "north", text(size: 8pt, fill: bad)[一次内存访问相当于两百多个周期])
  } else if stage == 1 {
    // 地址的三段与组相联的查找
    let wd(bits) = bits * 0.32
    let x0 = 0
    let segs = ((19, [标记 9], accent.lighten(65%)), (7, [组号 41], accent.lighten(85%)), (6, [偏移 12], luma(235)))
    let x = x0
    let mids = ()
    for (bits, lab, f) in segs {
      rect((x, 6.2), (x + wd(bits), 7.0), fill: f, stroke: 1.2pt + ink)
      content((x + wd(bits) / 2, 6.6), text(size: 8.5pt, lab))
      mids.push(x + wd(bits) / 2)
      x += wd(bits)
    }
    content((x + 0.2, 6.6), anchor: "west", text(size: 8pt)[地址 0x00012A4C，共 32 位])
    // 缓存阵列：128 组，每组 4 路
    let rows = ((0, [组 0]), (1, []), (2, [组 41]), (3, []), (4, [组 127]))
    for (i, lab) in rows {
      let y = 4.0 - i * 0.9
      let hot = i == 2
      for w in range(4) {
        let xx = 2.0 + w * 2.0
        rect((xx, y - 0.35), (xx + 1.9, y + 0.35), fill: if hot { accent.lighten(80%) } else { white }, stroke: 0.9pt + (if hot { accent } else { ink }))
        if i != 1 and i != 3 {
          content((xx + 0.55, y), text(size: 7.5pt)[标记])
          content((xx + 1.4, y), text(size: 7.5pt)[数据块])
        } else {
          content((xx + 0.95, y), text(size: 8pt)[⋮])
        }
      }
      content((1.8, y), anchor: "east", text(size: 8pt, fill: if hot { accent } else { ink }, lab))
    }
    for w in range(4) { content((2.95 + w * 2.0, 4.75), text(size: 8pt)[第 #w 路]) }
    // 组号选出一行
    line((mids.at(1), 6.2), (mids.at(1), 5.4), (-0.7, 5.4), (-0.7, 2.2), (0.1, 2.2), stroke: 1.3pt + accent, mark: aarrow)
    content((mids.at(1) + 0.3, 5.7), anchor: "west", text(size: 8pt, fill: accent)[组号选出一整行，不必逐行查找])
    // 标记与这一行的四个标记同时比较
    line((mids.at(0), 6.2), (mids.at(0), 5.1), (10.4, 5.1), (10.4, 2.2), stroke: 1.3pt + ink)
    for w in range(4) { line((10.4, 2.2), (9.9 - 0 * w, 2.2), stroke: 0pt) }
    line((10.4, 2.2), (10.0, 2.2), stroke: 1.3pt + ink, mark: arrow)
    content((10.7, 3.7), anchor: "west", text(size: 8pt)[标记与四路的标记 \ 同时比较，有一路 \ 相等且有效就命中])
    content((5.0, -0.6), text(size: 8pt)[偏移再从命中的数据块里取出所要的字节])
  } else if stage == 2 {
    // 缺失的重叠：阻塞缓存、非阻塞缓存与指针追逐
    let sc = 0.025
    let row(y, title, starts, note, hue, dep) = {
      content((-0.2, y), anchor: "east", text(size: 8.5pt, weight: "bold", title))
      for (i, s) in starts.enumerate() {
        let yy = y + (if dep { 0 } else { 0 })
        rect((s * sc, yy - 0.3 + 0), (s * sc + 100 * sc, yy + 0.3), fill: hue.lighten(i * 8%), stroke: 0.8pt + ink)
        content((s * sc + 50 * sc, yy), text(size: 7.5pt)[缺失 #(i + 1)])
      }
      content((470 * sc, y), anchor: "west", text(size: 8pt, note))
    }
    row(2.2, [阻塞缓存，四次缺失互不相关], (0, 100, 200, 300), [400 个周期], ink.lighten(55%), false)
    // 非阻塞：四条缺失错开几个周期同时在路上
    content((-0.2, 0.7), anchor: "east", text(size: 8.5pt, weight: "bold")[非阻塞缓存，四次缺失互不相关])
    for i in range(4) {
      let yy = 1.0 - i * 0.28
      rect((i * 6 * sc, yy - 0.12), (i * 6 * sc + 100 * sc, yy + 0.12), fill: accent.lighten(i * 8%), stroke: 0.6pt + ink)
    }
    content((470 * sc, 0.5), anchor: "west", text(size: 8pt, fill: accent)[略多于 100 个周期])
    row(-1.6, [非阻塞缓存，下一个地址依赖上一次的结果], (0, 100, 200, 300), [400 个周期，重叠不了], bad.lighten(30%), true)
    line((0, -2.4), (400 * sc, -2.4), stroke: 0.8pt + ink, mark: arrow)
    content((200 * sc, -2.75), text(size: 7.5pt)[时间，单位是周期，每次缺失按 100 个周期计])
  } else if stage == 3 {
    // 一致性：写之前先让别人的副本作废
    let panel(ox, title, s0, v0, s1, v1, note) = {
      content((ox + 2.0, 6.0), text(size: 9pt, weight: "bold", title))
      for (k, (st, v)) in ((s0, v0), (s1, v1)).enumerate() {
        let x = ox + k * 4.0
        box((x - 0.7, 4.5), (x + 1.3, 5.3), [核 #k], bg: luma(240))
        let dead = st == "I"
        rect((x - 0.7, 3.0), (x + 1.3, 4.0), radius: 0.1, fill: if dead { luma(235) } else { accent.lighten(80%) }, stroke: 1.2pt + (if dead { bad } else { accent }))
        content((x + 0.3, 3.5), text(size: 8pt, fill: if dead { bad } else { ink }, [x = #v \ #st]))
        line((x + 0.3, 4.5), (x + 0.3, 4.0), stroke: 1pt + ink, mark: arrow)
        line((x + 0.3, 3.0), (x + 0.3, 1.9), stroke: 1pt + ink)
      }
      box((ox - 0.7, 1.0), (ox + 5.3, 1.9), [内存里的 x = 5], bg: luma(245))
      content((ox + 2.0, 0.3), text(size: 8pt, fill: accent, note))
    }
    panel(0, [两个核都读过 x], "S", 5, "S", 5, [两份副本相同，都可以放心地读])
    panel(9.5, [核 0 要写 x], "M", 6, "I", 5, [先让核 1 的副本作废，再修改])
    content((7.3, 5.3), anchor: "north", text(size: 7.5pt, fill: ink)[S 表示共享 \ M 表示修改过 \ I 表示作废])
  } else if stage == 4 {
    // 存储缓冲：两个核都先把写放进缓冲，读直接去读缓存
    for (k, (w, r, v)) in (([x = 1], [r1 = y], [y]), ([y = 1], [r2 = x], [x])).enumerate() {
      let x = k * 6.0
      box((x, 6.0), (x + 4.0, 7.0), [核 #k：#w，然后 #r], bg: luma(240))
      line((x + 1.0, 6.0), (x + 1.0, 4.9), stroke: 1.2pt + accent, mark: aarrow)
      box((x + 0.2, 3.9), (x + 1.8, 4.9), [#w], bg: accent.lighten(65%), st: 1.2pt + accent)
      content((x + 1.0, 3.5), text(size: 7.5pt, fill: accent)[存储缓冲])
      line((x + 1.0, 3.2), (x + 1.0, 2.3), stroke: (paint: accent, thickness: 1pt, dash: "dashed"), mark: aarrow)
      content((x + 1.2, 2.75), anchor: "west", text(size: 7pt, fill: accent)[稍后写入缓存])
      line((x + 3.2, 6.0), (x + 3.2, 2.3), stroke: 1.5pt + bad, mark: barrow)
      content((x + 3.4, 4.3), anchor: "west", text(size: 7.5pt, fill: bad)[读直接 \ 去读缓存 \ 得到 0])
    }
    box((-0.3, 1.2), (9.9, 2.3), [缓存与内存：x = 0，y = 0，写还没有到达这里], bg: luma(245))
    content((4.8, 0.5), text(size: 8pt, fill: bad)[结果 r1 = 0，r2 = 0：两个读都排到了两个写的前面])
  } else if stage == 5 {
    // 地址翻译
    let seg(x, wd, lab, f) = { rect((x, 5.0), (x + wd, 5.8), fill: f, stroke: 1.2pt + ink); content((x + wd / 2, 5.4), text(size: 8pt, lab)) }
    seg(0, 1.8, [VPN[1]], accent.lighten(65%))
    seg(1.8, 1.8, [VPN[0]], accent.lighten(80%))
    seg(3.6, 2.2, [页内偏移], luma(235))
    content((0, 6.3), anchor: "west", text(size: 8pt)[虚拟地址，Sv32：10 位，10 位，12 位])
    box((7.8, 3.7), (11.4, 4.9), [TLB \ 最近用过的翻译], bg: accent.lighten(85%), st: 1.4pt + accent, fg: accent)
    line((5.8, 5.4), (7.0, 5.4), (7.0, 4.3), (7.8, 4.3), stroke: 1.2pt + ink, mark: arrow)
    box((14.0, 4.8), (17.6, 6.0), [物理地址 \ 去访问缓存], bg: luma(240))
    line((11.4, 4.5), (12.8, 4.5), (12.8, 5.4), (14.0, 5.4), stroke: 1.4pt + accent, mark: aarrow)
    content((11.6, 3.9), anchor: "west", text(size: 8pt, fill: accent)[命中：几乎不花时间])
    // 缺失时遍历页表
    box((7.8, 0.4), (11.4, 1.6), [页表遍历器 \ 缺失才启动], bg: white, st: 1.2pt + bad, fg: bad)
    line((9.6, 3.7), (9.6, 1.6), stroke: 1.2pt + bad, mark: barrow)
    content((9.8, 2.65), anchor: "west", text(size: 7.5pt, fill: bad)[缺失])
    box((13.0, 1.2), (15.0, 2.0), [第 1 级页表], bg: luma(245))
    box((16.0, 1.2), (18.0, 2.0), [第 0 级页表], bg: luma(245))
    line((11.4, 1.0), (12.2, 1.0), (12.2, 1.6), (13.0, 1.6), stroke: 1pt + bad, mark: barrow)
    line((15.0, 1.6), (16.0, 1.6), stroke: 1pt + bad, mark: barrow)
    content((15.5, 0.6), text(size: 7.5pt, fill: bad)[各读一次内存，共两次，再把结果填进 TLB])
    line((11.4, 0.8), (11.4, 0.8), stroke: 0pt)
  }
})
