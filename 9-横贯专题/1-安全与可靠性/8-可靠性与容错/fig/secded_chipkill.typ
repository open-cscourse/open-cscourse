// 图3：(72, 64) 扩展汉明 SEC-DED 伴随式判定与 Chipkill 跨颗粒符号纠错
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半部：(72, 64) SEC-DED
  rect((0, 0.0), (8.9, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((4.45, 7.75), anchor: "center", text(fill: blue)[(72, 64) 扩展汉明单纠双检（$d_min = 4$）])

  // 码字条
  boxnode(draw, (0.4, 6.25), (2.0, 7.2), tiny(text(fill: accent)[位 0\ 全局偶校验]), bg: blue_bg, c: accent)
  boxnode(draw, (2.1, 6.25), (4.7, 7.2), tiny(text(fill: blue)[7 位局部校验\ 位置 $1,2,4,dots,64$]), bg: blue_bg, c: blue)
  boxnode(draw, (4.8, 6.25), (8.5, 7.2), tiny[64 位有效数据载荷\ 空间开销 12.5%], bg: white, c: slate)

  // 伴随式判定三态卡片
  boxnode(draw, (0.4, 4.45), (8.5, 5.75),
    small(text(fill: green)[`syn == 0` 且 `odd == 0` ：零错直通输出]),
    bg: green_bg, c: green)

  boxnode(draw, (0.4, 2.55), (8.5, 4.1),
    small(text(fill: blue)[`odd == 1` ：单比特翻转（含第 0 位）\ 异或翻转第 `syn` 位即可 100% 复原]),
    bg: blue_bg, c: blue)

  boxnode(draw, (0.4, 0.55), (8.5, 2.2),
    small(text(fill: redc)[`syn != 0` 且 `odd == 0` ：双比特错误\ 拒绝误纠，上报不可纠机器检查异常]),
    bg: red_bg, c: redc)

  // 右半部：Chipkill 跨颗粒交错
  rect((9.4, 0.0), (17.8, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((13.6, 7.75), anchor: "center", text(fill: green)[Chipkill 跨 DRAM 颗粒符号纠错])

  // 6 颗示意芯片，第 3 颗标红失效
  for i in range(5) {
    let x0 = 9.8 + i * 1.54
    let is_bad = i == 2
    boxnode(draw, (x0, 5.65), (x0 + 1.32, 7.15),
      tiny(text(fill: if is_bad { redc } else { ink })[颗粒 #(i + 1)\ #(if is_bad { "整芯失效" } else { "x4 正常" })]),
      bg: if is_bad { red_bg } else { white },
      c: if is_bad { redc } else { slate })
    line((x0 + 0.66, 5.65), (x0 + 0.66, 4.7), stroke: 0.8pt + (if is_bad { redc } else { slate }), mark: arrow(if is_bad { redc } else { slate }))
  }

  boxnode(draw, (9.8, 3.25), (17.4, 4.7),
    small(text(fill: accent)[有限域 $"GF"(2^4)$ 符号级交错映射\ 单颗坏芯仅污染 1 个符号]),
    bg: blue_bg, c: accent)
  line((13.6, 3.25), (13.6, 2.35), stroke: 0.9pt + green, mark: arrow(green))

  boxnode(draw, (9.8, 0.55), (17.4, 2.35),
    small(text(fill: green)[内存控制器单符号纠错在线重构\ 抵御整颗 DRAM 裸片烧毁零停机]),
    bg: green_bg, c: green)
})
