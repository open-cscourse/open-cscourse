#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.15), (8.20, 8.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((4.10, 7.92), anchor: "center", [跨语言协同调测闭环])

  boxnode(draw, (0.40, 5.45), (7.80, 7.40),
    [待测 RTL 仿真核\ #small[经 DPI-C 或 C++ 封装\ 按拍同宿主软件交互]],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (0.40, 2.65), (3.90, 4.75),
    [参考模拟器\ #tiny[退休逐拍比对\ 失配录 FST]],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (4.30, 2.65), (7.80, 4.75),
    [虚拟外设板\ #tiny[映射串口开关\ 渲染 VGA]],
    bg: okcol.lighten(90%), c: okcol)

  line((2.15, 5.45), (2.15, 4.75), stroke: 0.85pt + bad, mark: arrow(bad))
  line((6.05, 5.45), (6.05, 4.75), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (0.40, 0.55), (7.80, 2.15),
    [免上板秒级编译排障],
    bg: white, c: accent)

  rect((8.70, 0.15), (17.20, 8.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((12.95, 7.92), anchor: "center", [流片签核四级阶梯])

  boxnode(draw, (9.05, 6.05), (16.85, 7.40),
    [1. 静态语法与 CDC 检查\ #tiny[毫秒级查截断、漏同步与毛刺]],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (9.05, 4.20), (16.85, 5.55),
    [2. RTL 仿真（X 乐观盲区）\ #tiny[`if (X)` 走假分支掩盖漏复位]],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (9.05, 2.35), (16.85, 3.70),
    [3. 零延时门级网表仿真\ #tiny[逻辑门传 X，暴露未复位源]],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (9.05, 0.50), (16.85, 1.85),
    [4. 反标 SDF 时序后仿真\ #tiny[代入寄生延迟，核验切频约束]],
    bg: white, c: accent, w: 0.9pt)

  line((12.95, 6.05), (12.95, 5.55), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.95, 4.20), (12.95, 3.70), stroke: 0.8pt + bad, mark: arrow(bad))
  line((12.95, 2.35), (12.95, 1.85), stroke: 0.8pt + okcol, mark: arrow(okcol))
})
