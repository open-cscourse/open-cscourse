// 页表项喷射自映射提权闭环与服务器 ECC 内存三位伴随式碰撞绕过
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.75), (17.6, 7.75), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.35), anchor: "center", text(fill: accent)[页表项喷射（PTE Spray）自映射内核提权闭环])

  boxnode(draw, (0.35, 4.15), (4.15, 6.85),
    small(text(fill: blue)[1. 离线扫描\ 锁定对齐 PFN 的\ 脆弱物理页 $R$]),
    bg: blue_bg, c: blue)
  line((4.15, 5.50), (4.70, 5.50), stroke: 0.9pt + slate, mark: arrow(slate))

  boxnode(draw, (4.70, 4.15), (8.55, 6.85),
    small(text(fill: orange)[2. 页表喷射\ 归还 $R$ 并大量 `mmap`\ 令页表落入 $R$]),
    bg: orange_bg, c: orange)
  line((8.55, 5.50), (9.10, 5.50), stroke: 0.9pt + slate, mark: arrow(slate))

  boxnode(draw, (9.10, 4.15), (12.95, 6.85),
    small(text(fill: redc)[3. 双侧翻位\ 敲翻页表项 PFN\ 改指自身另张页表]),
    bg: red_bg, c: redc)
  line((12.95, 5.50), (13.50, 5.50), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (13.50, 4.15), (17.25, 6.85),
    small(text(fill: redc)[4. 自映射接管\ 用户页直写页表\ 读写任意物理内存]),
    bg: red_bg, c: redc, w: 1.1pt)

  rect((0, 0), (17.6, 3.30), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 2.90), anchor: "center", text(fill: redc)[服务器 SEC-DED ECC 绕过（ECCploit）])

  boxnode(draw, (0.35, 0.35), (5.55, 2.45),
    small(text(fill: blue)[1. 纠错延迟侧信道\ 测微秒毛刺定位多脆弱字]),
    bg: blue_bg, c: blue)
  line((5.55, 1.40), (6.20, 1.40), stroke: 0.9pt + slate, mark: arrow(slate))

  boxnode(draw, (6.20, 0.35), (11.40, 2.45),
    small(text(fill: orange)[2. 同字翻 3 位碰撞\ 汉明距 4 致伴随式别名]),
    bg: orange_bg, c: orange)
  line((11.40, 1.40), (12.05, 1.40), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (12.05, 0.35), (17.25, 2.45),
    small(text(fill: redc)[3. 误纠第 4 位放行\ 零报警实现静默篡改]),
    bg: red_bg, c: redc)
})
