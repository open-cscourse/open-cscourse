// 把“全能的超级用户”拆成 41 项能力，再丢掉其中一项。蓝色是容器里那个进程还留着的，
// 红色是被清掉的那一项以及随之失败的操作。数字由 ../code/ns.c 与 ../code/cg.sh 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0, 2.6), (2.6, 3.3), small[传统的超级用户\ 一位开关])
  line((2.6, 2.95), (3.4, 2.95), stroke: 0.9pt + accent, mark: arrow(accent))
  // 41 个小格，第 21 个画成被丢掉的那一项
  let drop = 20
  for i in range(41) {
    let r = calc.div-euclid(i, 14)
    let c = calc.rem-euclid(i, 14)
    let x = 3.5 + c * 0.3
    let y = 3.25 - r * 0.32
    rect((x, y - 0.24), (x + 0.24, y), radius: 0.04,
      stroke: 0.4pt + (if i == drop { warn } else { accent }),
      fill: if i == drop { warn.lighten(60%) } else { accent.lighten(80%) })
  }
  content((7.8, 2.95), anchor: "west", tiny[`capabilities(7)` 列出 41 项，\ 本机 `cap_last_cap` 是 40])
  content((7.8, 2.3), anchor: "west", text(size: 5.8pt, fill: warn)[
    红色那一格是 `CAP_SYS_ADMIN`，\ 从有效集与许可集里一起清掉])
  // 结果
  unit(draw, (3.5, 1.0), (6.4, 1.6), tiny[清掉之前\ `sethostname("box")` 成功], new: true)
  unit(draw, (6.9, 1.0), (10.2, 1.6), tiny[清掉之后\ 返回 −1，`errno` 是 `EPERM`],
    col: warn, bg: warn.lighten(85%))
  line((6.4, 1.3), (6.9, 1.3), stroke: 0.8pt + warn, mark: arrow(warn))
})
