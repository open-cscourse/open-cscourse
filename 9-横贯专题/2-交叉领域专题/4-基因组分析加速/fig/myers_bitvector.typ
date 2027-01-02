// Myers 机器字位向量编辑距离算法与加法进位链列并行机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.75), anchor: "center", [Myers 机器字位向量编辑距离算法与硬件进位链列并行])

  // 左侧：三值差分不变量与位向量编码
  boxnode(draw, (0.4, 3.85), (5.3, 6.1),
    small(text(fill: blue)[垂直差分三值不变量\ $Delta v_(i,j) = D[i,j] - D[i-1,j]$\ 严格属于 `{-1, 0, +1}`]),
    bg: blue_bg, c: blue)

  line((2.85, 3.85), (2.85, 2.95), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (0.4, 0.5), (5.3, 2.95),
    small(text(fill: blue)[两枚 64 位寄存器编码\ `VP` 记 $+1$，`VN` 记 $-1$\ 双 0 记 $0$，配底端 $D[m,j]$]),
    bg: white, c: blue)

  // 中部：读入参考字符与硬件进位链传播
  line((5.3, 4.95), (5.9, 4.95), stroke: 0.85pt + orange, mark: arrow(orange))
  line((5.3, 1.7), (5.9, 1.7), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (5.9, 3.85), (12.1, 6.1),
    small(text(fill: orange)[读入参考第 $j$ 列字符 `ch`\ 查 64 位相等掩码 `PEQ[ch]`\ 匹配位为 1，失配位为 0]),
    bg: orange_bg, c: orange)

  line((9.0, 3.85), (9.0, 2.95), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (5.9, 0.5), (12.1, 2.95),
    small(text(fill: orange)[硬件加法进位链单拍纵向传播\ `xh = (((eq&vp)+vp)^vp)|eq`\ 跨 64 格并行消除循环依赖]),
    bg: orange_bg, c: orange)

  // 右侧：无分支更新与 64x 并行输出
  line((12.1, 4.95), (12.7, 4.95), stroke: 0.85pt + green, mark: arrow(green))
  line((12.1, 1.7), (12.7, 1.7), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.7, 3.85), (17.2, 6.1),
    small(text(fill: green)[十余条无分支位运算\ 同步更新水平 `PH`/`MH`\ 与下一列 `VP`/`VN`]),
    bg: green_bg, c: green)

  line((14.95, 3.85), (14.95, 2.95), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.7, 0.5), (17.2, 2.95),
    small(text(fill: green)[字长级 64 倍并行收益\ 降至 $O(n ceil(m / w))$\ 仿射空位延伸至 WFA]),
    bg: green_bg, c: green)
})
