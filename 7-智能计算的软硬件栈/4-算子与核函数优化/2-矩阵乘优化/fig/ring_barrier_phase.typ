// 图 7：环形缓冲区满空双屏障与奇偶相位位翻转复用协议。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：单槽位状态机 (y: 4.10 .. 7.45)
  rect((0.0, 4.10), (17.55, 7.45), radius: 0.16, fill: gray_f, stroke: 0.85pt + blue_s)
  content((8.78, 7.02), anchor: "center", text(weight: "bold", fill: blue_s)[环形槽位 $s$ 满空双屏障与奇偶相位状态机])

  card(draw, (0.45, 4.95), (4.85, 6.55),
    [*空闲态 `EMPTY`*\
     #small[`empty[s]` 翻相放行]],
    bg: green_f, stroke_c: green_s)

  card(draw, (6.45, 4.95), (11.10, 6.55),
    [*TMA 异步写数*\
     #small[登记字节硬件扣减]],
    bg: orange_f, stroke_c: orange_s)

  card(draw, (12.70, 4.95), (17.10, 6.55),
    [*满载态 `FULL`*\
     #small[`full[s]` 翻相唤醒]],
    bg: blue_f, stroke_c: blue_s)

  line((4.85, 5.75), (6.45, 5.75), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
  content((5.65, 6.15), anchor: "center", small[等空通过])

  line((11.10, 5.75), (12.70, 5.75), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  content((11.90, 6.15), anchor: "center", small[字节归零])

  line((14.90, 4.95), (14.90, 4.50), (2.65, 4.50), (2.65, 4.95), stroke: 0.9pt + green_s, mark: arrow(green_s))
  content((8.78, 4.30), anchor: "center", small[读毕提交空屏障到达，下一圈期望相位异或翻转])

  // 下半部：S = 2 双槽位连续 4 步时序 (y: 0.0 .. 3.70)
  rect((0.0, 0.0), (17.55, 3.70), radius: 0.16, fill: gray_f, stroke: 0.85pt + gray_s)
  content((8.78, 3.30), anchor: "center", text(weight: "bold")[双槽位（$S = 2$）连续 $4$ 步回绕时序])

  content((1.45, 2.38), anchor: "center", small[*生产者*])
  content((1.45, 0.95), anchor: "center", small[*消费者*])

  let p_steps = (
    (2.55, 5.85, [步 $0$ 写槽 $0$\ 相位 $0$], blue_f, blue_s),
    (6.05, 9.35, [步 $1$ 写槽 $1$\ 相位 $0$], blue_f, blue_s),
    (9.55, 13.15, [步 $2$ 复写槽 $0$\ 等空后翻相 $1$], orange_f, orange_s),
    (13.35, 16.95, [步 $3$ 复写槽 $1$\ 等空后翻相 $1$], orange_f, orange_s),
  )
  for (x0, x1, txt, bgc, stc) in p_steps {
    card(draw, (x0, 1.78), (x1, 2.98), small(txt), bg: bgc, stroke_c: stc)
  }

  let c_steps = (
    (3.15, 6.45, [步 $0$ 读槽 $0$\ 等满相 $0$], green_f, green_s),
    (6.65, 9.95, [步 $1$ 读槽 $1$\ 等满相 $0$], green_f, green_s),
    (10.15, 13.75, [步 $2$ 读槽 $0$\ 等满相 $1$], green_f, green_s),
    (13.95, 17.30, [步 $3$ 读槽 $1$\ 等满相 $1$], green_f, green_s),
  )
  for (x0, x1, txt, bgc, stc) in c_steps {
    card(draw, (x0, 0.35), (x1, 1.55), small(txt), bg: bgc, stroke_c: stc)
  }

  line((6.45, 0.95), (9.55, 2.38), stroke: (paint: red_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(red_s))
})
