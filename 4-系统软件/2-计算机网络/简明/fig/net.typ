// 计算机网络：一根有容量的管子。stage 0 管子与队列，1 封装，2 窗口，3 拥塞窗口，4 服务器，5 一次访问的往返次数。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let light = accent.lighten(88%)
#let grey = luma(240)
#let bx(a, b, label, fl: white, sc: ink, sz: 9pt, w: 1.2pt, bold: false) = {
  import draw: *
  rect(a, b, fill: fl, stroke: w + sc, radius: 0.1)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: sz, fill: sc, weight: if bold { "bold" } else { "regular" }, label))
}
#let arr(..p, c: ink, w: 1.2pt, both: false, dash: none) = {
  import draw: *
  line(..p, stroke: (paint: c, thickness: w, dash: dash), mark: if both { (start: ">", end: ">", fill: c, scale: 0.65) } else { (end: ">", fill: c, scale: 0.65) })
}
#let small(x) = text(size: 7.5pt, x)
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    bx((0, 1.0), (2.6, 2.6), [发送方], fl: grey)
    bx((17.4, 1.0), (20.0, 2.6), [接收方], fl: grey)
    for x in (6.6, 12.6) {
      bx((x, 0.4), (x + 3.4, 3.2), [], sc: accent, fl: light)
      content((x + 1.7, 2.8), text(size: 7.5pt, fill: accent)[路由器（存储转发）])
      for k in range(4) {
        let filled = k < 3
        rect((x + 0.3 + k * 0.7, 0.8), (x + 0.3 + k * 0.7 + 0.5, 1.9), fill: if filled { accent.lighten(40%) } else { white }, stroke: 0.8pt + accent)
      }
      content((x + 1.7, 0.1), anchor: "north", text(size: 7.5pt, fill: accent)[输出队列])
    }
    arr((2.6, 1.8), (6.6, 1.8), c: ink)
    arr((10.0, 1.8), (12.6, 1.8), c: ink)
    arr((16.0, 1.8), (17.4, 1.8), c: ink)
    arr((10.0, 1.8), (12.6, 1.8), c: ink)
    content((10, -1.0), small[传输时延：把分组放上链路所需的时间，等于分组长度除以带宽，1500 字节在 1 Gb/s 上约 12 微秒])
    content((10, -1.7), small[传播时延：信号走完链路所需的时间，光纤中约 5 微秒每公里])
    content((10, -2.4), small[排队时延：分组在路由器队列里等待的时间，队列越长越大，队列满了新来的分组就被丢掉])
  } else if stage == 1 {
    let seg = ((0, 1.6, [帧头 \ 14 B], true), (1.6, 4.4, [IP 头 \ 20 B], true), (4.4, 7.2, [TCP 头 \ 20 B], true),
               (7.2, 15.2, [应用数据，最多 1460 B], false), (15.2, 16.6, [帧尾 \ 4 B], true))
    for (x0, x1, l, h) in seg {
      rect((x0, 0), (x1, 1.3), fill: if h { light } else { white }, stroke: 1.2pt + if h { accent } else { ink })
      content(((x0 + x1) / 2, 0.65), text(size: 7.5pt, l))
    }
    let br(x0, x1, y, l) = {
      line((x0, y), (x0, y + 0.3), (x1, y + 0.3), (x1, y), stroke: 1pt + ink)
      content(((x0 + x1) / 2, y + 0.7), text(size: 8pt, l))
    }
    br(4.4, 15.2, 1.6, [TCP 报文段：端口号区分主机上的进程，序号与确认号保证可靠])
    br(1.6, 15.2, 3.0, [IP 分组：IP 地址让路由器把它送到目的主机])
    br(0, 16.6, 4.4, [以太网帧：MAC 地址只在同一个局域网内有意义；一个帧最多承载 1500 B 的 IP 分组])
  } else if stage == 2 {
    let panel(x0, title, n, gap) = {
      content((x0 + 2.5, 7.4), text(weight: "bold", fill: accent, title))
      line((x0, 6.6), (x0, 0.2), stroke: 1pt + ink)
      line((x0 + 5, 6.6), (x0 + 5, 0.2), stroke: 1pt + ink)
      content((x0, 6.95), small[发送方])
      content((x0 + 5, 6.95), small[接收方])
      for k in range(n) {
        let y = 6.3 - k * gap
        arr((x0, y), (x0 + 5, y - 1.3), c: accent, w: 1.1pt)
      }
      for k in range(n) {
        let y = 6.3 - k * gap - 1.3
        arr((x0 + 5, y), (x0, y - 1.3), c: ink, w: 0.8pt, dash: "dashed")
      }
    }
    panel(0, [停等：每个往返只发一个分组], 2, 2.7)
    panel(8.5, [窗口：一个往返内连续发出许多个分组], 5, 0.45)
    content((6.4, -0.5), small[实线是数据，虚线是确认。链路带宽 1 Gb/s，往返时间 40 ms 时，管子里能容纳约 5 MB])
    content((6.4, -1.2), small[停等每 40 ms 送出一个 1500 B 的分组，只用了带宽的万分之三])
  } else if stage == 3 {
    let X(t) = t * 0.55
    let Y(w) = w * 0.2
    let pts = ((0, 1), (1, 2), (2, 4), (3, 8), (4, 16))
    for t in range(5, 13) { pts.push((t, 16 + (t - 4))) }
    pts.push((12, 24))
    pts.push((13, 12))
    for t in range(14, 25) { pts.push((t, 12 + (t - 13))) }
    pts.push((24, 24)); pts.push((25, 12))
    line(..pts.map(p => (X(p.at(0)), Y(p.at(1)))), stroke: 1.8pt + accent)
    line((0, 0), (0, 6.0), stroke: 1pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
    line((0, 0), (15, 0), stroke: 1pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
    content((0.1, 6.3), anchor: "west", small[窗口：飞行中未确认的分组数])
    content((15, -0.35), anchor: "north-east", small[时间，以往返时间为单位])
    line((0, Y(12)), (14.4, Y(12)), stroke: (paint: ink, dash: "dashed", thickness: 0.8pt))
    content((14.5, Y(12) - 0.05), anchor: "west", small[管子刚好装满])
    line((0, Y(24)), (14.4, Y(24)), stroke: (paint: bad, dash: "dashed", thickness: 0.8pt))
    content((14.5, Y(24)), anchor: "west", text(size: 7.5pt, fill: bad)[队列也满，开始丢包])
    content((1.2, 3.4), text(size: 7.5pt, fill: accent)[慢启动，\ 每个往返翻倍])
    content((4.6, 5.25), text(size: 7.5pt, fill: accent)[拥塞避免，每个往返加一])
    content((8.8, 1.5), text(size: 7.5pt, fill: accent)[丢包后窗口减半])
    arr((8.3, 1.9), (7.35, 2.5), c: accent, w: 0.8pt)
  } else if stage == 4 {
    content((3.5, 7.2), text(weight: "bold", fill: accent)[每个连接一个线程])
    for i in range(4) {
      let y = 5.7 - i * 1.5
      circle((0, y), radius: 0.4, fill: light, stroke: 1pt + accent)
      content((0, y), small[#(i + 1)])
      bx((2.4, y - 0.5), (5.8, y + 0.5), [线程 #(i + 1)], sz: 7.5pt, sc: accent, fl: light)
      arr((0.4, y), (2.4, y), c: accent, w: 1pt)
    }
    content((3.5, -0.3), small[大多数时间阻塞在 read 上；连接上万时，上万个栈和调度])
    line((8.3, 0), (8.3, 7.6), stroke: (paint: luma(180), dash: "dashed"))
    content((13.5, 7.2), text(weight: "bold", fill: accent)[一个线程加 epoll])
    for i in range(4) {
      let y = 5.7 - i * 1.5
      circle((9.4, y), radius: 0.4, fill: light, stroke: 1pt + accent)
      content((9.4, y), small[#(i + 1)])
      arr((9.8, y), (11.6, 3.7), c: accent, w: 1pt)
    }
    bx((11.6, 2.6), (14.2, 4.8), [epoll \ 就绪表], sz: 7.5pt, sc: accent, fl: light)
    bx((15.6, 2.6), (18.4, 4.8), [事件循环], sz: 7.5pt, sc: ink)
    arr((14.2, 3.7), (15.6, 3.7), c: accent)
    arr((17.0, 2.6), (17.0, 1.5), (13.0, 1.5), (13.0, 2.6), c: ink, w: 1pt)
    content((15.0, 1.1), small[只处理已经有数据的连接])
    content((13.5, -0.3), small[每次返回的是就绪的那几个连接])
  } else if stage == 5 {
    let u = 4.0
    let bar(y, items, tag) = {
      let x = 0
      for (w, l, c) in items {
        rect((x * u, y), ((x + w) * u, y + 1.1), fill: c, stroke: 1.1pt + accent)
        content(((x + w / 2) * u, y + 0.55), text(size: 7.5pt, l))
        x += w
      }
      content((-0.3, y + 0.55), anchor: "east", small(tag))
      line((x * u, y + 0.55), ((x * u + 0.5), y + 0.55), stroke: 0pt)
    }
    bar(4.2, ((0.5, [DNS], light), (1, [TCP 握手], light), (1, [TLS 握手], light), (1, [HTTP], accent.lighten(55%))), [第一次访问])
    bar(2.2, ((1, [HTTP], accent.lighten(55%)),), [连接已建立])
    bar(0.2, ((0.5, [DNS], light), (1, [QUIC 握手], light), (1, [HTTP], accent.lighten(55%))), [QUIC])
    for k in range(4) {
      line((k * u, -0.5), (k * u, -0.3), stroke: 0.8pt + ink)
      content((k * u, -0.8), small[#k])
    }
    line((0, -0.4), (4.0 * 3.5, -0.4), stroke: 0.8pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
    content((14.6, -0.4), anchor: "west", small[往返时间])
    content((4.0 * 2.55, 5.6), small[约 3.5 个往返才拿到第一个字节])
  }
})
