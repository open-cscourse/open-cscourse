// 图6：车规错拍双核锁步（DCLS）与航天三模冗余（TMR）及可靠度翻转曲线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半部：错拍双核锁步（DCLS），左右双轨垂直流向零交叉
  rect((0, 0.0), (8.4, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + accent)
  content((4.2, 7.75), anchor: "center", text(fill: accent)[车规错拍双核锁步（DCLS，检错导向）])

  // 左轨：主核 -> 输出延迟 2 拍
  boxnode(draw, (0.45, 5.9), (3.9, 7.0), small(text(fill: blue)[主核（Master）\ 正常执行]), bg: blue_bg, c: blue)
  line((2.18, 5.9), (2.18, 5.35), stroke: 0.85pt + blue, mark: arrow(blue))
  boxnode(draw, (0.45, 4.25), (3.9, 5.35), small(text(fill: orange)[输出延迟 2 拍\ 移位寄存器]), bg: orange_bg, c: orange)
  line((2.18, 4.25), (2.18, 3.65), stroke: 0.85pt + slate, mark: arrow(slate))

  // 右轨：输入延迟 2 拍 -> 影子核
  boxnode(draw, (4.5, 5.9), (7.95, 7.0), small(text(fill: orange)[输入延迟 2 拍\ 躲避同拍毛刺]), bg: orange_bg, c: orange)
  line((6.22, 5.9), (6.22, 5.35), stroke: 0.85pt + orange, mark: arrow(orange))
  boxnode(draw, (4.5, 4.25), (7.95, 5.35), small(text(fill: blue)[影子核（Checker）\ 滞后 2 拍复算]), bg: blue_bg, c: blue)
  line((6.22, 4.25), (6.22, 3.65), stroke: 0.85pt + slate, mark: arrow(slate))

  // 底部比较器
  boxnode(draw, (0.65, 2.35), (7.75, 3.65),
    small(text(fill: redc)[硬件逐周期总线比较器\ 失配即纳秒级报警切入安全态]),
    bg: red_bg, c: redc)

  content((4.2, 1.3), anchor: "center", tiny(text(fill: slate)[同一瞬态电压毛刺命中两核不同指令\ 彻底暴露共模翻转，满足车规 ASIL-D]))

  // 右半部：三模冗余（TMR）与可靠度翻转曲线
  rect((8.9, 0.0), (17.8, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((13.35, 7.75), anchor: "center", text(fill: green)[航天三模冗余（TMR，实时掩蔽单错）])

  boxnode(draw, (9.4, 6.45), (12.4, 7.25), tiny[模块 $M_1$], bg: green_bg, c: green)
  boxnode(draw, (9.4, 5.45), (12.4, 6.25), tiny[模块 $M_2$], bg: green_bg, c: green)
  boxnode(draw, (9.4, 4.45), (12.4, 5.25), tiny(text(fill: redc)[模块 $M_3$ 出错]), bg: red_bg, c: redc)

  line((12.4, 6.85), (13.4, 5.85), stroke: 0.8pt + green, mark: arrow(green))
  line((12.4, 5.85), (13.4, 5.85), stroke: 0.8pt + green, mark: arrow(green))
  line((12.4, 4.85), (13.4, 5.85), stroke: 0.8pt + redc, mark: arrow(redc))

  boxnode(draw, (13.4, 4.75), (17.3, 6.95),
    small(text(fill: accent)[三取二表决器\ 可靠度 $R_v$\ 实时掩蔽单错]),
    bg: blue_bg, c: accent)

  // 可靠度曲线小图
  rect((9.4, 0.4), (17.3, 4.1), radius: 0.10, fill: white, stroke: 0.65pt + border)
  line((10.3, 0.9), (16.8, 0.9), stroke: 0.75pt + slate, mark: arrow(slate))
  line((10.3, 0.9), (10.3, 3.8), stroke: 0.75pt + slate, mark: arrow(slate))
  content((16.5, 0.62), anchor: "center", tiny[单模块 $R$])
  content((9.85, 3.55), anchor: "center", tiny[$R_"sys"$])

  line((10.3, 0.9), (16.3, 3.5), stroke: (paint: slate, thickness: 0.8pt, dash: "dashed"))
  bezier((10.3, 0.9), (13.3, 2.2), (11.5, 0.92), (12.4, 1.45), stroke: 1.35pt + redc)
  bezier((13.3, 2.2), (16.3, 3.5), (14.2, 2.95), (15.1, 3.48), stroke: 1.35pt + green)
  circle((13.3, 2.2), radius: 0.08, fill: orange, stroke: 0.6pt + orange)

  content((13.3, 1.35), anchor: "center", tiny(text(fill: orange)[翻转点 $R = 0.5$]))
  content((15.25, 2.45), anchor: "center", tiny(text(fill: green)[$R > 0.5$ 增益]))
  content((11.55, 2.55), anchor: "center", tiny(text(fill: redc)[$R < 0.5$ 反恶化]))
})
