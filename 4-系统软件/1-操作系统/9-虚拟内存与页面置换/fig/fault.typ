// 第 0 步：一次缺页的完整路径，以及合法性判定之后分出的三条岔路。
// 各条路的代价由 ../code/v0.c 在本机测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 2.1
  let g = 0.38
  let step(i) = i * (w + g)
  backbone(draw, hi: (0, 1, 2, 3, 4, 5), y: 2.6)

  // 判定的第一个出口：地址不在任何区间里，或者区间不许这样访问
  unit(draw, (4.3, 1.1), (7.1, 2.0),
    small[不合法：送 SIGSEGV\ 或 SIGBUS，进程结束], col: warn, bg: warn.lighten(91%))
  line((step(3) + w / 2, 2.6), (step(3) + w / 2, 2.3), (5.7, 2.3), (5.7, 2.0),
    stroke: 1pt + warn, mark: arrow(warn))

  // 第二个出口：合法，于是按区间记着的后备对象去备这一页
  unit(draw, (8.0, 1.45), (10.6, 2.05), small[匿名页：清零的页框\ 实测 3 微秒], new: true)
  unit(draw, (8.0, 0.55), (10.6, 1.15), small[文件页已在页缓存\ 次缺页], new: true)
  unit(draw, (10.9, 0.55), (14.3, 1.15),
    small[文件页不在页缓存：读盘\ 主缺页，实测 790 微秒], col: warn, bg: warn.lighten(91%))
  line((step(4) + w / 2, 2.6), (step(4) + w / 2, 2.3), (9.3, 2.3), (9.3, 2.05),
    stroke: 1pt + accent, mark: arrow(accent))
  line((9.3, 1.45), (9.3, 1.15), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.6, 0.85), (10.9, 0.85), stroke: 0.8pt + warn, mark: arrow(warn))
})
