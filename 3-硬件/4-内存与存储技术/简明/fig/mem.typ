// 内存与存储技术。stage 0 阵列、缓冲、接口，1 DRAM 阵列，2 行命中与冲突，3 闪存的异地写，4 写放大，5 数据搬运的能量。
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

#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 三种存储器都是：很大的阵列，一个缓冲，一个更小的接口
    let cols = (
      ([DRAM], [一个 bank，数万行], [行缓冲，约 8 KiB], [一次突发 64 字节]),
      ([闪存], [一个平面，几千个块，\ 每块几百页], [页缓冲，4 到 16 KiB], [按页读写，按块擦除]),
      ([磁盘], [盘面，几百万个磁道], [磁头下的一条磁道], [一个扇区，512 字节或 4 KiB]),
    )
    for (k, (n, a, b, c)) in cols.enumerate() {
      let x = k * 6.6
      content((x + 2.6, 7.0), text(size: 10pt, weight: "bold", fill: accent, n))
      rect((x, 4.2), (x + 5.2, 6.4), radius: 0.15, fill: luma(240), stroke: 1.3pt + ink)
      content((x + 2.6, 5.3), text(size: 8.5pt, a))
      rect((x + 0.5, 2.3), (x + 4.7, 3.4), radius: 0.15, fill: accent.lighten(80%), stroke: 1.3pt + accent)
      content((x + 2.6, 2.85), text(size: 8.5pt, fill: accent, b))
      rect((x + 0.2, 0.5), (x + 5.0, 1.5), radius: 0.15, fill: white, stroke: 1.3pt + ink)
      content((x + 2.6, 1.0), text(size: 7.5pt, c))
      line((x + 2.6, 4.2), (x + 2.6, 3.4), stroke: 1.3pt + ink, mark: arrow)
      line((x + 2.6, 2.3), (x + 2.6, 1.5), stroke: 1.3pt + ink, mark: arrow)
    }
    content((-0.4, 5.3), anchor: "east", text(size: 8pt)[阵列，大而慢，\ 保存数据])
    content((-0.4, 2.85), anchor: "east", text(size: 8pt, fill: accent)[缓冲，一整行 \ 一起读出])
    content((-0.4, 1.0), anchor: "east", text(size: 8pt)[接口，处理器 \ 真正要的])
  } else if stage == 1 {
    // DRAM 阵列：字线、位线、单元、灵敏放大器
    let n = 4
    let hot = 1
    for j in range(n) {
      let x = 1.2 + j * 1.8
      line((x, 4.7), (x, 1.2), stroke: 1pt + ink)
    }
    for i in range(n) {
      let y = 4.0 - i * 1.0
      line((0.2, y), (7.6, y), stroke: if i == hot { 2pt + accent } else { 1pt + ink })
      for j in range(n) {
        let x = 1.2 + j * 1.8
        rect((x - 0.28, y - 0.28), (x + 0.28, y + 0.28), fill: if i == hot { accent.lighten(55%) } else { white }, stroke: 1pt + (if i == hot { accent } else { ink }))
      }
    }
    content((0.1, 4.0 - hot * 1.0), anchor: "east", text(size: 8pt, fill: accent)[字线 \ 被激活])
    content((4.1, 4.85), text(size: 8pt)[位线，每根接一列单元])
    // 灵敏放大器
    for j in range(n) {
      let x = 1.2 + j * 1.8
      line((x - 0.4, 0.2), (x + 0.4, 0.2), (x, 0.9), (x - 0.4, 0.2), stroke: 1.2pt + accent)
    }
    rect((0.6, 0.0), (7.6 - 0.2, -0.45), fill: accent.lighten(80%), stroke: 1.2pt + accent)
    content((4.0, -0.22), text(size: 8pt, fill: accent)[灵敏放大器，同时也是行缓冲])
    line((1.2 + 2 * 1.8, -0.45), (1.2 + 2 * 1.8, -1.2), stroke: 1.2pt + ink, mark: arrow)
    content((1.2 + 2 * 1.8 + 0.2, -1.1), anchor: "west", text(size: 8pt)[只选出处理器要的几列])
    // 说明
    content((8.2, 3.5), anchor: "west", text(size: 8pt)[一个单元：一个晶体管 \ 加一个电容，电容里 \ 的电荷代表 0 或 1])
    content((8.2, 1.7), anchor: "west", text(size: 8pt, fill: accent)[激活一行时，整行的 \ 电荷同时流到位线上， \ 被放大后存进行缓冲])
  } else if stage == 2 {
    // 行命中、空行和行冲突的时间（DDR4-3200，22-22-22）
    let sc = 0.2
    let seg(x0, w, lab, f) = {
      rect((x0 * sc, 0), (x0 * sc + w * sc - 0.03, 0.8), fill: f, stroke: 0.8pt + ink)
      content(((x0 + w / 2) * sc, 0.4), text(size: 7.5pt, lab))
    }
    let row(y, title, segs, note, hue) = {
      group({
        translate((0, y))
        content((-0.2, 0.4), anchor: "east", text(size: 8.5pt, weight: "bold", title))
        for (x0, w, lab, f) in segs { seg(x0, w, lab, f) }
        content((44 * sc, 0.4), anchor: "west", text(size: 8.5pt, fill: hue, note))
      })
    }
    let pre = bad.lighten(55%)
    let act = ink.lighten(65%)
    let rd = accent.lighten(55%)
    row(3.0, [行命中], ((0, 13.75, [读], rd),), [约 14 ns], accent)
    row(1.7, [行空闲], ((0, 13.75, [激活], act), (13.75, 13.75, [读], rd)), [约 28 ns], ink)
    row(0.4, [行冲突], ((0, 13.75, [预充电], pre), (13.75, 13.75, [激活], act), (27.5, 13.75, [读], rd)), [约 41 ns], bad)
    line((0, -0.4), (41.25 * sc, -0.4), stroke: 0.8pt + ink, mark: arrow)
    content((20 * sc, -0.75), text(size: 7.5pt)[时间。DDR4-3200 的三个主要时延都是 22 个时钟，每个 13.75 ns])
  } else if stage == 3 {
    // 闪存的异地写：先擦后写，所以更新一页就写到别处，映射表指向新位置
    let pages(y, st, mapnote) = {
      
      for (i, (lab, kind)) in st.enumerate() {
        let f = if kind == "ok" { accent.lighten(70%) } else if kind == "dead" { bad.lighten(75%) } else if kind == "new" { accent.lighten(30%) } else { white }
        let sk = if kind == "dead" { 1pt + bad } else { 1pt + ink }
        rect((i * 1.3, y), (i * 1.3 + 1.2, y + 0.8), fill: f, stroke: sk)
        content((i * 1.3 + 0.6, y + 0.4), text(size: 8.5pt, fill: if kind == "dead" { bad } else { ink }, lab))
      }
      content((8 * 1.3 + 0.2, y + 0.4), anchor: "west", text(size: 8pt, mapnote))
    }
    content((0, 4.9), anchor: "west", text(size: 8pt)[一个块里的八页，闪存只能往空页里写，不能原地改写])
    pages(3.5, (([A], "ok"), ([B], "ok"), ([C], "ok"), ([D], "ok"), ([], "free"), ([], "free"), ([], "free"), ([], "free")), [映射表：B 在第 1 页])
    pages(1.5, (([A], "ok"), ([B], "dead"), ([C], "ok"), ([D], "ok"), ([B'], "new"), ([], "free"), ([], "free"), ([], "free")), [映射表：B 在第 4 页])
    content((5.2, 0.9), text(size: 8pt, fill: bad)[更新 B：写进空页，旧页标为无效，只改映射表])
    content((5.2, 0.35), text(size: 8pt)[无效的页要等整个块擦除之后才能再用])
    line((1.3 * 1 + 0.6, 3.5), (1.3 * 1 + 0.6, 2.4), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
    line((1.3 * 4 + 0.6, 3.4), (1.3 * 4 + 0.6, 2.4), stroke: 1.2pt + accent, mark: aarrow)
    line((1.3 + 0.6, 3.5), (1.3 * 4 + 0.6, 3.5), stroke: 0pt)
  } else if stage == 4 {
    // 写放大：垃圾回收的块里有效页占比为 u 时，每写一个用户页，闪存实际写 1/(1-u) 页
    let sx = 8.0
    let sy = 0.32
    line((0, 0), (sx + 0.4, 0), stroke: 1pt + ink, mark: arrow)
    line((0, 0), (0, 12 * sy + 0.4), stroke: 1pt + ink, mark: arrow)
    let pts = ()
    for i in range(0, 91) { let u = i / 100; pts.push((u * sx / 0.95 * 0.95 / 1.0 * 1.0, calc.min(1 / (1 - u), 12) * sy)) }
    line(..pts, stroke: 1.8pt + accent)
    for v in (0.0, 0.5, 0.8, 0.9) {
      line((v * sx, 0), (v * sx, -0.1), stroke: 1pt + ink)
      content((v * sx, -0.4), text(size: 7.5pt)[#calc.round(v * 100)%])
    }
    for (u, w) in ((0.5, 2), (0.8, 5), (0.9, 10)) {
      circle((u * sx, w * sy), radius: 0.12, fill: accent, stroke: none)
      line((u * sx, w * sy), (u * sx, 0), stroke: (paint: accent, thickness: 0.6pt, dash: "dashed"))
      content((u * sx - 0.2, w * sy + 0.1), anchor: "south-east", text(size: 8pt, fill: accent, weight: "bold")[#w 倍])
    }
    for v in (1, 5, 10) {
      line((-0.1, v * sy), (0, v * sy), stroke: 1pt + ink)
      content((-0.2, v * sy), anchor: "east", text(size: 7.5pt)[#v])
    }
    content((sx / 2, -0.95), text(size: 8pt)[被回收的块里仍然有效的页所占的比例])
    content((0.2, 12 * sy + 0.7), anchor: "west", text(size: 8pt)[写放大：闪存实际写入的页数与用户写入的页数之比])
  } else if stage == 5 {
    // 一次运算与一次访存的能量（约 45 nm 工艺的估计值），对数坐标
    let items = (
      ([32 位整数加], 0.1, ink.lighten(55%)),
      ([32 位浮点加], 0.9, ink.lighten(55%)),
      ([32 位浮点乘], 3.7, ink.lighten(55%)),
      ([从 8 KiB 的 SRAM 读 32 位], 5, accent.lighten(40%)),
      ([从 DRAM 读 32 位], 640, bad.lighten(25%)),
    )
    let L(v) = (calc.log(v, base: 10) + 1.3) * 2.0
    for (i, (n, v, c)) in items.enumerate() {
      let y = 4.0 - i * 1.0
      content((-0.2, y), anchor: "east", text(size: 8.5pt, n))
      rect((0, y - 0.3), (L(v), y + 0.3), fill: c, stroke: none)
      content((L(v) + 0.2, y), anchor: "west", text(size: 8.5pt, [#v pJ]))
    }
    line((0, 4.6), (0, -0.5), stroke: 0.8pt + ink)
    content((0, -0.9), anchor: "west", text(size: 7.5pt)[横条的长度按对数画，实际相差远大于图上看到的])
  }
})
