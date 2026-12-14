// 第 3 步：反向传播从后往前算，靠后的层先出梯度，所以可以边算边发。上面一条是算完再发，
// 下面一条是装满一桶就发。绿色是藏进反向传播里的通信，红色是藏不住、必须在步末等的部分。
// 时间轴按 ../code/d3.c 在两个进程、每进程四个样本下的实测画，1 厘米等于 2.4 毫秒。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let sc = 1.0 / 2.4
  let bar(y, t0, t1, col, body) = {
    rect((t0 * sc, y), (t1 * sc, y + 0.42), radius: 0.05, stroke: 0.8pt + col,
      fill: col.lighten(85%))
    content(((t0 + t1) / 2 * sc, y + 0.21), align(center, tiny[#body]))
  }
  // 上面一条：全部算完再发一次
  content((-0.12, 2.11), anchor: "east", small[算完再发])
  bar(1.9, 0, 2.0, ink, [前向])
  bar(1.9, 2.0, 14.1, ink, [反向：层 63 算到层 0，梯度攒着])
  bar(1.9, 14.1, 22.0, warn, [等 8.1 MiB 全归约])
  // 下面一条：装满一桶就发
  content((-0.12, 0.71), anchor: "east", small[边算边发])
  bar(0.5, 0, 2.0, ink, [前向])
  bar(0.5, 2.0, 16.4, ink, [反向：一桶就绪就发起非阻塞全归约])
  bar(0.5, 16.4, 16.53, warn, [])
  content((16.8 * sc, 1.12), anchor: "west", tiny(text(fill: warn)[收尾 0.12 毫秒]))
  // 桶在反向过程中陆续发出
  for k in range(6) {
    let t = 3.4 + k * 2.2
    line((t * sc, 0.5), (t * sc, 0.18), mark: arrow(good), stroke: 0.9pt + good)
    rect((t * sc, -0.42), ((t + 2.0) * sc, -0.06), radius: 0.04, stroke: 0.7pt + good,
      fill: good.lighten(88%))
    content(((t + 1.0) * sc, -0.24), tiny[桶 #k])
  }
  content((17.4 * sc, -0.24), anchor: "west", tiny[……共 128 桶])
  // 时间轴
  line((0, -0.75), (23 * sc, -0.75), stroke: 0.7pt + ink)
  for t in (0, 5, 10, 15, 20) {
    line((t * sc, -0.75), (t * sc, -0.85), stroke: 0.7pt + ink)
    content((t * sc, -0.95), anchor: "north", tiny[#t])
  }
  content((23.4 * sc, -0.95), anchor: "north-west", tiny[毫秒])
  content((-1.5, -1.3), anchor: "north-west", note(13.0cm)[两条线做的事一模一样，差别只在什么时候把梯度交出去。算完再发时那 8.1 MiB 的全归约整整 7.95 毫秒都露在外面；按 32 KiB 装桶、算完一桶就发，同样的字节数只剩 0.12 毫秒的收尾，每步从 22.0 毫秒降到 16.5 毫秒。绿色的桶是示意，实测这一步发了 128 桶。])
})
