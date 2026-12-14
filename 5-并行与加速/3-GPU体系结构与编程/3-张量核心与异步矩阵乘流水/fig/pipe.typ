// 三种流水的时间线。上面两种是本小节在模型机上跑过的，最下面一种按公开材料画出，
// 本机没有能跑它的硬件，图里不含任何实测的周期数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let seg(x0, w, y, c, lab) = {
    rect((x0, y), (x0 + w, y + 0.44), stroke: 0.5pt + c, fill: c.lighten(85%))
    content((x0 + w / 2, y + 0.22), tiny(lab))
  }
  let band(y, title, note) = {
    content((-0.15, y + 0.22), anchor: "east", small(title))
    content((11.6, y + 0.22), anchor: "west", text(fill: luma(110), tiny(note)))
  }

  // 一份分块
  let y1 = 3.1
  band(y1, [一份分块], [])
  for j in range(2) {
    let x = j * 5.1
    seg(x, 1.2, y1, ink, [取数])
    seg(x + 1.2, 1.5, y1, warn, [等 200 拍])
    seg(x + 2.7, 0.7, y1, ink, [写便笺])
    seg(x + 3.4, 0.45, y1, gold, [屏障])
    seg(x + 3.85, 0.6, y1, accent, [装载])
    seg(x + 4.45, 0.45, y1, accent, [乘加])
    seg(x + 4.9, 0.2, y1, gold, [])
  }
  content((5.1, y1 - 0.3), anchor: "north", tiny[每一轮都从头等一次取数延迟])

  // 双缓冲
  let y2 = 1.7
  band(y2, [双缓冲], [])
  for j in range(2) {
    let x = j * 3.2
    seg(x, 0.9, y2, ink, [取下一块])
    seg(x + 0.9, 0.6, y2, accent, [装载])
    seg(x + 1.5, 0.45, y2, accent, [乘加])
    seg(x + 1.95, 0.8, y2, warn, [等取数])
    seg(x + 2.75, 0.45, y2, gold, [屏障])
  }
  content((3.2, y2 - 0.3), anchor: "north",
    tiny[取数与计算之间只隔着一条装载和一条乘加，200 拍的延迟还是盖不住])

  // 异步拷贝加线程束专用化
  let y3 = -0.95
  content((-0.15, y3 + 0.68), anchor: "east", small[异步拷贝\ 加专用化])
  let roles = ((0.0, accent, [拷贝], [搬运线程束：发起异步拷贝，立刻去发下一次]),
               (-0.6, ink, [乘加], [矩阵乘线程束：等屏障，算第 j 块]),
               (-1.2, gold, [写回], [写回线程束：取回累加器，写出第 j−1 块]))
  for (dy, c, tag, lab) in roles {
    for j in range(4) {
      seg(j * 1.7, 1.55, y3 + dy + 1.2, c, tag)
    }
    content((6.95, y3 + dy + 1.42), anchor: "west", tiny(lab))
  }
  content((3.4, y3 - 0.95), anchor: "north",
    tiny[三段同时在跑，屏障只负责交接“这一级填满了”和“这一级可以覆盖了”])
})
