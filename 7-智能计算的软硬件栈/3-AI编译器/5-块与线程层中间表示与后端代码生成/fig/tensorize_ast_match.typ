// 7.3.5 内层微块循环子树与硬件矩阵原语的同构张量化匹配
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左：调度后循环程序
  card(draw, (0.0, 3.1), (5.2, 5.0),
    [外层分块网格循环\ #small[`m0, n0, k0` 切分大矩阵]],
    tone: "grey")

  line((2.6, 3.1), (2.6, 2.4), stroke: 0.85pt + c_grey, mark: arrow(c_grey))

  card(draw, (0.0, 0.0), (5.2, 2.4),
    [最内层标量乘加子树\ #small[`mi, ni, ki` 跨度 16×16×16]\ #small[共 4096 次标量乘加]],
    tone: "orange")

  // 中：编译器四项同构核验
  card(draw, (6.2, -0.1), (11.8, 5.1),
    [编译器张量化四项核验\ #v(2pt)
     #small[1. 微块尺寸匹配 16×16×16]\
     #small[2. 仿射下标与乘加归约]\
     #small[3. 片上共享内存与寄存器域]\
     #small[4. 行步长满足 8 元素对齐]],
    tone: "blue")

  // 右：单条硬件矩阵原语
  card(draw, (12.8, 1.1), (17.2, 3.9),
    [单条硬件矩阵原语\ #v(2pt)
     #small[GPU `mma.sync` 指令]\
     #small[或达芬奇 Cube `mad`]],
    tone: "green")

  line((5.2, 1.2), (6.2, 2.2), stroke: 0.95pt + c_orange, mark: arrow(c_orange))
  line((11.8, 2.5), (12.8, 2.5), stroke: 0.95pt + c_green, mark: arrow(c_green))
})
