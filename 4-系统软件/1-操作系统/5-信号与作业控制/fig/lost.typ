// 第 1 步：同一种信号不排队。屏蔽期间连送五次，内核只在位向量里点亮同一位，
// 解除屏蔽之后处理函数只执行一次。时间线上的事件次序由 ../code/s1.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 2.1
  let u = 1.5
  // 两条轨道
  content((x0 - 0.2, 3.25), anchor: "east", small[主程序])
  content((x0 - 0.2, 2.35), anchor: "east", small[pending 的那一位])
  content((x0 - 0.2, 1.45), anchor: "east", small[处理函数])
  line((x0, 0.95), (x0 + 6.6 * u / 1.5, 0.95), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + 6.6 * u / 1.5 + 0.1, 0.95), anchor: "west", small[时间])
  // 主程序的五次 raise
  rect((x0, 3.0), (x0 + 0.5 * u, 3.5), fill: grey, stroke: 0.5pt + ink)
  content((x0 + 0.25 * u, 3.25), tiny[屏蔽])
  for k in range(5) {
    let xx = x0 + (0.7 + k * 0.5) * u
    line((xx, 3.5), (xx, 3.0), stroke: 0.8pt + ink, mark: arrow(ink))
    content((xx, 3.56), anchor: "south", tiny[#(k + 1)])
  }
  content((x0 + 1.45 * u, 3.9), anchor: "south", tiny[五次 `raise(SIGUSR1)`])
  rect((x0 + 3.3 * u, 3.0), (x0 + 3.9 * u, 3.5), fill: accent.lighten(80%), stroke: 0.5pt + accent)
  content((x0 + 3.6 * u, 3.25), tiny[解除屏蔽])
  // pending 位：第一次送达时点亮，一直亮到解除屏蔽
  rect((x0 + 0.7 * u, 2.1), (x0 + 3.3 * u, 2.6), fill: warn.lighten(85%), stroke: 0.6pt + warn)
  content((x0 + 2.0 * u, 2.35), tiny(text(fill: warn)[这一位一直是 1，后四次送达无事发生]))
  rect((x0 + 3.3 * u, 2.1), (x0 + 3.9 * u, 2.6), fill: grey, stroke: 0.5pt + ink)
  content((x0 + 3.6 * u, 2.35), tiny[清零])
  // 处理函数只跑一次
  rect((x0 + 3.45 * u, 1.2), (x0 + 3.95 * u, 1.7), fill: accent.lighten(70%), stroke: 0.6pt + accent)
  content((x0 + 3.7 * u, 1.45), tiny[执行一次])
  line((x0 + 3.6 * u, 2.1), (x0 + 3.7 * u, 1.7), stroke: 0.8pt + accent, mark: arrow(accent))
  content((0.0, 0.7), anchor: "north-west", box(width: 13.6cm, small[
    实测送五次、解除屏蔽前 `sigpending` 报告有一个待处理、处理函数只执行一次。
    信号因此只能表示“某件事发生过”，不能用来数事情发生了几次；要数就得在处理函数里
    用一个不阻塞的循环把所有已经发生的事一次收干净。]))
})
