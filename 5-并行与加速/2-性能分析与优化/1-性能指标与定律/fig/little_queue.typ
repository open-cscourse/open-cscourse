// 5.2.1 利特尔定律在途字节管道模型与排队系统尾延迟非线性拐点图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半部 (x in [0, 6.55]): 利特尔定律硬件管道模型
  unit(draw, (0, 5.25), (6.55, 6.15),
    align(center)[*利特尔定律 $L = lambda W$ 的硬件管道推论* \
      #tiny[填满管道所需在途字节数 $B_"flight" = "BW" times "RTT"$]],
    new: true, w: 0.85pt)

  // 绘制管道圆筒示意
  rect((0.35, 3.70), (6.20, 4.72), radius: 0.14, fill: accent.lighten(92%), stroke: 0.9pt + accent)
  for i in range(6) {
    let bx = 0.62 + i * 0.90
    rect((bx, 3.88), (bx + 0.66, 4.54), radius: 0.06, fill: accent.lighten(55%), stroke: 0.65pt + accent)
    content((bx + 0.33, 4.21), anchor: "center", tiny[请求])
  }
  line((0.18, 3.70), (0.18, 4.72), stroke: 0.75pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.6))
  content((0.30, 4.96), anchor: "west", tiny[管道截面积即峰值带宽 $"BW"$])
  line((0.35, 3.44), (6.20, 3.44), stroke: 0.75pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.6))
  content((3.27, 3.18), anchor: "center", tiny[管道长度即单次访问往返延迟 $"RTT"$])

  // 两个硬件实例对比框 (高 2.70 cm，上下留白充裕)
  unit(draw, (0, 0.18), (3.14, 2.88),
    align(center)[#text(fill: accent)[*CPU 主存 DDR5*] \ #v(2pt)
      #tiny[$"BW" = 100$ GB/s \ $"RTT" = 80$ ns \ 需 $8000$ B 在途数据 \ 折合 $125$ 条缓存行 \ 单核缺失槽位难填满]],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (3.41, 0.18), (6.55, 2.88),
    align(center)[#text(fill: gold)[*AI 加速器 HBM3*] \ #v(2pt)
      #tiny[$"BW" = 3350$ GB/s \ $"RTT" = 100$ ns \ 需 $335$ KB 在途数据 \ 逾两千笔并发访存 \ 靠数万线程掩盖延迟]],
    bg: gold.lighten(93%), c: gold, w: 0.8pt)

  // 右半部: M/M/1 队列利用率-尾延迟曲棍球棒曲线
  let ox = 8.05
  let oy = 0.85
  let pw = 5.55
  let ph = 4.75
  let px(rho) = ox + rho * pw
  let py(mult) = oy + (mult / 50.0) * ph

  rect((px(0.0), oy), (px(0.75), oy + ph), fill: okcol.lighten(93%), stroke: none)
  rect((px(0.75), oy), (px(1.0), oy + ph), fill: warn.lighten(92%), stroke: none)
  content((px(0.38), oy + ph - 0.34), anchor: "center", tiny(text(fill: okcol.darken(10%))[*平稳运行区* ($rho < 0.75$)]))
  content((px(0.875), oy + ph - 0.34), anchor: "center", tiny(text(fill: warn)[*排队剧增区*]))

  for r in (0.25, 0.50, 0.75, 1.00) {
    line((px(r), oy), (px(r), oy + ph), stroke: (paint: ink.lighten(70%), thickness: 0.5pt, dash: "dashed"))
    content((px(r), oy - 0.23), anchor: "center", tiny[#r])
  }
  content((ox, oy - 0.23), anchor: "center", tiny[0])
  for m in (10, 20, 30, 40, 50) {
    line((ox, py(m)), (ox + pw, py(m)), stroke: (paint: ink.lighten(75%), thickness: 0.5pt))
    content((ox - 0.14, py(m)), anchor: "east", tiny[#(str(m) + "x")])
  }

  line((ox, oy), (ox + pw + 0.20, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.22), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.25), anchor: "center", small[服务部件利用率 $rho = lambda / mu$])
  content((ox + 0.05, oy + ph + 0.38), anchor: "west", small[归一化延迟 $W / S$（空载服务时间倍数）])

  let mean_pts = ()
  for i in range(0, 99) {
    let r = i * 0.01
    let w = 1.0 / (1.0 - r)
    mean_pts.push((px(r), py(w)))
  }
  line(..mean_pts, stroke: 1.15pt + accent)

  let p99_pts = ()
  for i in range(0, 91) {
    let r = i * 0.01
    let w99 = 4.60517 / (1.0 - r)
    p99_pts.push((px(r), py(w99)))
  }
  line(..p99_pts, stroke: 1.25pt + warn)

  circle((px(0.80), py(23.03)), radius: 0.08, fill: warn, stroke: none)
  content((px(0.76), py(26.0)), anchor: "east", tiny(text(fill: warn)[*p99 尾延迟* ($rho=0.8$ 时达 $23 S$)]))
  circle((px(0.95), py(20.0)), radius: 0.08, fill: accent, stroke: none)
  content((px(0.84), py(6.8)), anchor: "east", tiny(text(fill: accent)[*平均延迟* $1 / (1 - rho)$]))
})
