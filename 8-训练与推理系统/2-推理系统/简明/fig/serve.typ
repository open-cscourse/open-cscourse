// 推理服务的一拍，以及围绕它的几件事。
// stage 0 一个请求的一生，1 一拍带多少词元，2 显存分账，3 连续批处理，4 分页与共享，5 预填充解码分离，6 投机解码。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)

#canvas(length: 0.8cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  let ma = (end: ">", fill: accent, scale: 0.7)

  if stage == 0 {
    // 一个请求的一生
    let h = 0.9
    rect((0, 0), (1.6, h), radius: 0.06, stroke: 1.1pt + ink, fill: luma(238))
    content((0.8, h / 2), text(size: 8pt)[排队])
    rect((1.6, 0), (4.4, h), radius: 0.06, stroke: 1.2pt + accent, fill: accent.lighten(55%))
    content((3.0, h / 2), text(size: 8pt)[预填充])
    for k in range(6) {
      let x = 4.4 + k * 0.95
      rect((x, 0), (x + 0.9, h), radius: 0.05, stroke: 1.1pt + accent, fill: accent.lighten(84%))
      content((x + 0.45, h / 2), text(size: 7.5pt)[解码])
    }
    content((4.4 + 6 * 0.95 + 0.6, h / 2), anchor: "west", text(size: 8pt)[……])
    // 吐出的词元
    for k in range(6) {
      let x = 4.4 + k * 0.95 + 0.45
      line((x, h), (x, h + 0.5), stroke: 0.9pt + accent, mark: ma)
      content((x, h + 0.85), text(size: 7pt, fill: accent)[词元 #(k + 1)])
    }
    // 键值缓存阶梯
    let y0 = -4.4
    rect((1.6, y0), (4.4, y0 + 0.75), stroke: 0.9pt + bad, fill: bad.lighten(85%))
    content((3.0, y0 + 0.375), text(size: 7.5pt, fill: bad)[整段提示的键值])
    for k in range(6) {
      let x = 4.4 + k * 0.95
      rect((x, y0), (x + 0.9, y0 + 0.75 + (k + 1) * 0.16), stroke: 0.9pt + bad, fill: bad.lighten(88%))
    }
    content((6.0, y0 - 0.55), text(size: 8pt, fill: bad)[键值缓存每一步长一点，直到请求结束才整块释放])
    // 指标
    line((0, -1.15), (5.3, -1.15), stroke: 1pt + ink, mark: (start: ">", end: ">", fill: ink, scale: 0.6))
    content((2.65, -1.55), text(size: 7.5pt)[首词元时延])
    line((5.35, -1.15), (6.25, -1.15), stroke: 1pt + ink, mark: (start: ">", end: ">", fill: ink, scale: 0.6))
    content((5.8, -2.15), anchor: "west", text(size: 7.5pt)[每个输出词元的间隔，约 5 到 10 毫秒])
    line((5.8, -1.9), (5.8, -1.35), stroke: 0.7pt + ink)
  } else if stage == 1 {
    // 一拍的账：读一遍权重是固定开销，带的词元越多越划算
    let rows = ((1, [1 个]), (16, [16 个]), (64, [64 个]), (128, [128 个]))
    for (i, r) in rows.enumerate() {
      let (b, lab) = r
      let y = -i * 1.45
      content((-0.25, y + 0.75), anchor: "east", text(size: 8pt)[这一拍带 #lab 词元])
      content((-0.25, y + 0.2), anchor: "east", text(size: 7.5pt, fill: accent)[算术强度 #(2 * b)])
      rect((0, y), (5.2, y + 0.95), radius: 0.06, stroke: 1.1pt + accent, fill: accent.lighten(60%))
      content((2.6, y + 0.475), text(size: 8pt)[把全部权重读一遍])
      let w = 0.0345 * b
      rect((5.35, y), (5.35 + calc.max(w, 0.06), y + 0.95), radius: 0.06,
        stroke: 1.1pt + accent, fill: accent.lighten(85%))
      if w > 1.2 { content((5.35 + w / 2, y + 0.475), text(size: 7.5pt)[算这些词元]) }
      if b == 1 {
        content((5.6, y + 0.475), anchor: "west", text(size: 7.5pt)[算的时间只有读的三百分之一])
      } else if b == 128 {
        content((5.35 + w + 0.25, y + 0.475), anchor: "west", text(size: 7.5pt, fill: bad)[算的时间追上来了])
      }
    }
    content((5.2, -5.3), text(size: 8.5pt)[读权重的那一段与这一拍带多少词元无关，所以带的词元越多，每个词元摊到的时间越少])
    content((5.2, -5.95), text(size: 8.5pt, fill: bad)[带到几百个词元以后，算的那一段才追上来，解码重新变成算力受限])
  } else if stage == 2 {
    // 显存分账：一张 40 GB 的卡服务 130 亿参数的模型
    let H = 6.4
    let total = 40
    let segs = ((26, [权重 26 GB], accent.lighten(55%)), (1, [], luma(235)), (13, [键值缓存 13 GB], bad.lighten(80%)))
    let y = 0
    for (v, lab, col) in segs {
      let hh = v / total * H
      rect((0, y), (2.6, y + hh), stroke: 1.1pt + ink, fill: col)
      if lab != [] { content((1.3, y + hh / 2), text(size: 8pt, lab)) }
      y += hh
    }
    content((1.3, H + 0.45), text(size: 8.5pt)[一张 40 GB 的卡])
    content((-0.2, 26.5 / 40 * H), anchor: "east", text(size: 7.5pt)[临时缓冲])
    line((-0.15, 26.5 / 40 * H), (0.3, 26.5 / 40 * H), stroke: 0.6pt + ink)
    // 推导
    let x0 = 4.4
    content((x0, H - 0.3), anchor: "west", text(size: 8.5pt)[每个词元的键和值：])
    content((x0 + 0.5, H - 1.0), anchor: "west", text(size: 8.5pt)[$2 times 40 "层" times 40 "头" times 128 times 2 "字节" = 800 "KB"$])
    content((x0, H - 1.9), anchor: "west", text(size: 8.5pt, fill: bad)[13 GB 只够放一万六千个词元，])
    content((x0, H - 2.6), anchor: "west", text(size: 8.5pt, fill: bad)[每段对话按两千个词元算，同时只能服务八个])
    content((x0, H - 3.8), anchor: "west", text(size: 8.5pt)[让一个查询头组共用一组键值，这一项按比例缩小；])
    content((x0, H - 4.5), anchor: "west", text(size: 8.5pt)[八分之一的键值头，同样的显存就能多服务八倍的请求])
    content((x0, H - 5.7), anchor: "west", text(size: 8.5pt)[决定并发的通常不是算力，])
    content((x0, H - 6.4), anchor: "west", text(size: 8.5pt)[而是显存里还剩多少地方放键值缓存])
  } else if stage == 3 {
    // 静态批与连续批
    let u = 0.52
    let h = 0.46
    let draw-req(y, start, len, lab, col) = {
      for t in range(len) {
        rect(((start + t) * u, y), ((start + t) * u + u, y + h), stroke: 0.6pt + accent, fill: col)
      }
      content((start * u - 0.25, y + h / 2), anchor: "east", text(size: 7pt, lab))
    }
    // 上：静态批，整批一起开始、一起结束
    let top = 0
    let lens = (3, 9, 4, 6)
    for (i, L) in lens.enumerate() {
      let y = top - i * (h + 0.1)
      draw-req(y, 0, L, [请求 #(i + 1)], accent.lighten(62%))
      for t in range(L, 9) {
        rect((t * u, y), (t * u + u, y + h), stroke: 0.5pt + ink.lighten(70%), fill: luma(240))
      }
    }
    content((9 * u / 2, top + 0.85), text(size: 8.5pt)[整批一起发车，先写完的要等最长的那个])
    content((9 * u + 0.3, top - 1.5), anchor: "west", text(size: 8pt, fill: bad)[灰色的格子是白跑的算力，\ 新到的请求也要等下一批])
    // 下：连续批，每一拍重新组队
    let bot = -4.2
    let starts = (0, 0, 3, 4)
    for (i, L) in lens.enumerate() {
      let y = bot - i * (h + 0.1)
      draw-req(y, starts.at(i), L, [请求 #(i + 1)], accent.lighten(78%))
    }
    content((9 * u / 2, bot + 0.85), text(size: 8.5pt)[每一拍重新组队：谁结束谁下车，排队的立刻上车])
    content((9 * u + 0.3, bot - 1.5), anchor: "west", text(size: 8pt, fill: accent)[没有空格子，\ 等待的时间也短得多])
  } else if stage == 4 {
    // 连续预留的浪费 vs 分页与共享
    let u = 0.3
    let h = 0.62
    content((2.7, 2.4), text(size: 8.5pt)[按最大长度连续预留])
    rect((0, 0.9), (5.4, 0.9 + h), stroke: 1.1pt + ink, fill: white)
    rect((0, 0.9), (1.1, 0.9 + h), stroke: 1.1pt + accent, fill: accent.lighten(60%))
    content((0.55, 0.9 + h / 2), text(size: 7pt)[已用])
    content((3.3, 0.9 + h / 2), text(size: 7.5pt, fill: bad)[这一大片永远用不到])
    content((2.7, 0.35), text(size: 8pt, fill: bad)[实测只有二到四成真的装着词元])
    // 分页
    content((2.7, -1.3), text(size: 8.5pt)[按块分配，块表记住每一块在哪])
    for (i, y) in (-2.4, -3.3).enumerate() {
      content((-0.3, y + h / 2), anchor: "east", text(size: 7.5pt)[请求 #(i + 1)])
      for k in range(5) {
        let shared = k < 2
        rect((k * 1.0, y), (k * 1.0 + 0.9, y + h), radius: 0.05,
          stroke: 1pt + (if shared { bad } else { accent }),
          fill: if shared { bad.lighten(80%) } else { accent.lighten(78%) })
        content((k * 1.0 + 0.45, y + h / 2), text(size: 7pt)[块])
      }
    }
    content((5.3, -2.85), anchor: "west", text(size: 8pt, fill: bad)[前两块是同一段系统提示，\ 两个请求指向同一份物理块])
    content((2.2, -4.2), text(size: 8pt)[每个请求最多浪费一块，剩下的零头只有百分之几])
  } else if stage == 5 {
    // 预填充与解码分离
    rect((0, 0.6), (2.0, 2.0), radius: 0.1, stroke: 1.2pt + ink, fill: luma(243))
    content((1.0, 1.3), text(size: 8pt)[路由器])
    content((1.0, 2.35), text(size: 7.5pt)[请求进来])
    rect((3.6, 1.9), (7.2, 3.3), radius: 0.12, stroke: 1.3pt + accent, fill: accent.lighten(80%))
    content((5.4, 2.6), text(size: 8.5pt)[预填充池])
    content((5.4, 1.5), text(size: 7.5pt)[一次算完整段提示，受算力限制])
    rect((9.4, -0.5), (13.0, 0.9), radius: 0.12, stroke: 1.3pt + accent, fill: accent.lighten(62%))
    content((11.2, 0.2), text(size: 8.5pt)[解码池])
    content((11.2, -0.9), text(size: 7.5pt)[每拍一个词元，受带宽限制])
    line((2.0, 1.6), (3.6, 2.6), stroke: 1.1pt + ink, mark: m)
    line((7.2, 2.6), (9.4, 0.9), stroke: 1.3pt + bad, mark: (end: ">", fill: bad, scale: 0.7))
    content((8.5, 2.3), anchor: "west", text(size: 7.5pt, fill: bad)[把这段提示的\ 键值缓存传过去])
    line((2.0, 0.9), (5.0, -2.1), (9.4, -0.3), stroke: (dash: "dashed", thickness: 1pt, paint: ink))
    content((5.3, -2.35), anchor: "west", text(size: 7.5pt)[同一个人的下一轮对话，路由器会把它送回缓存着前缀的那台机器])
    content((6.5, -3.5), text(size: 8.5pt)[两段的瓶颈不同，分开以后可以各自配置并各自扩缩；代价是键值缓存要跨机传输])
  } else if stage == 6 {
    // 投机解码
    let u = 1.3
    let h = 0.7
    content((-0.3, 2.3 + h / 2), anchor: "east", text(size: 8pt)[小模型起草])
    for k in range(4) {
      rect((k * u, 2.3), (k * u + 0.9, 2.3 + h), radius: 0.06, stroke: 1pt + accent, fill: accent.lighten(80%))
      content((k * u + 0.45, 2.3 + h / 2), text(size: 7.5pt)[草稿 #(k + 1)])
      if k < 3 { line((k * u + 0.9, 2.3 + h / 2), ((k + 1) * u, 2.3 + h / 2), stroke: 0.9pt + accent, mark: ma) }
    }
    content((4 * u + 0.3, 2.3 + h / 2), anchor: "west", text(size: 8pt)[小模型跑四步，每步只要大模型的百分之几])
    for k in range(4) {
      line((k * u + 0.45, 2.3), (k * u + 0.45, 1.3), stroke: 0.8pt + ink.lighten(30%), mark: m)
    }
    content((-0.3, 0.6 + h / 2), anchor: "east", text(size: 8pt)[大模型一次验证])
    rect((0, 0.6), (3 * u + 0.9, 0.6 + h), radius: 0.06, stroke: 1.2pt + ink, fill: luma(240))
    content((1.9, 0.6 + h / 2), text(size: 8pt)[一次前向，同时检查这四个])
    for (k, ok) in ((0, true), (1, true), (2, true), (3, false)).map(x => x) {
      let col = if ok { accent } else { bad }
      rect((k * u, -0.7), (k * u + 0.9, -0.7 + h), radius: 0.06, stroke: 1pt + col,
        fill: if ok { accent.lighten(60%) } else { bad.lighten(82%) })
      content((k * u + 0.45, -0.7 + h / 2), text(size: 7.5pt, fill: col, if ok { [收下] } else { [改掉] }))
    }
    content((4 * u + 0.3, -0.7 + h / 2), anchor: "west", text(size: 8pt)[接受前三个，第四个用大模型自己的结果替换])
    content((4.3, -1.9), text(size: 8.5pt)[一次前向产出了四个词元，而这一次前向的时间几乎没变])
    content((4.3, -2.6), text(size: 8.5pt, fill: bad)[只在批量小的时候划算：批量一大，多算的那些就不再是白送的了])
  }
})
