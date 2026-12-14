// 第 5 步：以“计数清零”作放行条件的屏障在第一次复用时就坏掉，以及翻转标志的修法。
// 红色是出错的两步，蓝色是修好之后的放行条件。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let step(x, y, w, body, kind) = {
    let c = if kind == "bad" { warn } else if kind == "fix" { accent } else { ink }
    rect((x, y), (x + w, y + 0.95), radius: 0.1, stroke: 1pt + c,
      fill: if kind == "bad" { warn.lighten(92%) }
        else if kind == "fix" { accent.lighten(90%) } else { grey })
    content((x + w / 2, y + 0.48), align(center, tiny(text(fill: c, body))))
  }
  step(0.0, 2.3, 3.3, [T0 到 T2 先后到达\ `count` 加到 3，各自等着清零], "ok")
  step(3.8, 2.3, 3.3, [T3 最后到达，`count` 变 4\ 于是置 `count = 0` 并广播], "ok")
  step(7.6, 2.3, 3.3, [T3 立刻进入下一轮\ `count` 又被加回 1], "bad")
  line((3.35, 2.78), (3.75, 2.78), stroke: 0.8pt + ink, mark: arrow(ink))
  line((7.15, 2.78), (7.55, 2.78), stroke: 0.8pt + ink, mark: arrow(ink))
  line((9.25, 2.25), (9.25, 1.95), (1.65, 1.95), (1.65, 1.6),
    stroke: 0.9pt + warn, mark: arrow(warn))
  step(0.0, 0.6, 3.3, [T0 到 T2 醒来重查\ `count` 是 1 不是 0，再睡], "bad")
  step(3.8, 0.6, 3.3, [四条线程全停住\ 实测屏障只放行了 1 个], "bad")
  step(7.6, 0.6, 3.3, [修法：每轮翻转 `sense`\ 等的是 `sense == s`], "fix")
  line((3.35, 1.08), (3.75, 1.08), stroke: 0.8pt + warn, mark: arrow(warn))
  line((7.15, 1.08), (7.55, 1.08), stroke: 0.8pt + accent, mark: arrow(accent))
  content((0.0, 0.3), anchor: "north-west", small[
    `count` 这个量在下一轮会被改回去，所以它不能当放行信号。\
    `sense` 每轮只翻一次，早一步进入下一轮的线程也翻不动它；实测修好之后十万轮一次也没卡住。])
})
