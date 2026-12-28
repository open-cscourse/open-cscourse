// 7.3.5 内层循环子树模式匹配与硬件矩阵原语张量化下降示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏：7.3.4 分块调度后的循环级张量程序
  rect((0, 0.25), (4.35, 4.85), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((2.175, 4.55), anchor: "center", small[*调度后循环级张量程序*])

  unit(draw, (0.25, 2.85), (4.10, 4.20),
    [*外层网格与分块循环*\ #v(2pt) #tiny[沿 M、N、K 维切分大张量 \ 定位当前 16×16×16 微块]],
    bg: white)

  unit(draw, (0.25, 0.50), (4.10, 2.55),
    [*最内层三重标量乘加子树*\ #v(2pt) #tiny[`for mi, ni, ki in [0, 16)` \ `C[mi,ni] += A[mi,ki]*B[ki,ni]` \ 共 4096 次标量乘加运算]],
    bg: warn.lighten(92%), c: warn, w: 0.9pt)

  // 中栏：编译器张量化匹配与片上存储改写遍
  rect((5.00, 0.25), (9.20, 4.85), radius: 0.12, fill: accent.lighten(94%), stroke: 0.85pt + accent)
  content((7.10, 4.55), anchor: "center", small(text(fill: accent)[*编译器张量化与存储改写*]))

  unit(draw, (5.25, 3.15), (8.95, 4.20),
    [*一、硬件原语规约声明*\ #v(1pt) #tiny[声明 16×16×16 微块迭代域 \ 限定存储作用域与对齐步长]],
    new: true)

  unit(draw, (5.25, 1.83), (8.95, 2.88),
    [*二、语法子树同构匹配*\ #v(1pt) #tiny[核验循环边界与仿射下标映射 \ 校验累加归约语义等价性]],
    new: true)

  unit(draw, (5.25, 0.50), (8.95, 1.55),
    [*三、片上存储与屏障注入*\ #v(1pt) #tiny[分配共享内存与寄存器片段 \ 自动插入异步拷贝与等待屏障]],
    new: true)

  // 右栏：目标加速器底层指令流
  rect((9.85, 0.25), (14.20, 4.85), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink)
  content((12.025, 4.55), anchor: "center", small[*目标加速器底层执行流*])

  unit(draw, (10.10, 3.15), (13.95, 4.20),
    [*异步 DMA 搬运指令*\ #v(1pt) #tiny[`cp.async` 或达芬奇 MTE 队列 \ 全局显存直达片上高速缓存]],
    bg: white)

  unit(draw, (10.10, 1.83), (13.95, 2.88),
    [*数据就绪同步屏障*\ #v(1pt) #tiny[`wait_group` 与块内同步原语 \ 确保片上输入分块写入完毕]],
    bg: white)

  unit(draw, (10.10, 0.50), (13.95, 1.55),
    [*单条硬件矩阵原语调用*\ #v(1pt) #tiny[Tensor Core `mma.sync` 指令 \ 或达芬奇 Cube `mad` 矩阵指令]],
    bg: okc.lighten(90%), c: okc, w: 0.9pt)

  // 跨栏连接箭头
  line((4.10, 1.52), (5.25, 2.35), stroke: 0.9pt + warn, mark: arrow(warn))
  content((4.67, 2.32), anchor: "center", tiny(text(fill: warn)[子树\ 匹配]))

  line((4.10, 3.52), (5.25, 1.02), stroke: 0.8pt + accent, mark: arrow(accent))

  line((8.95, 1.02), (10.10, 3.67), stroke: 0.8pt + accent, mark: arrow(accent))
  line((8.95, 1.02), (10.10, 2.35), stroke: 0.8pt + accent, mark: arrow(accent))
  line((8.95, 2.35), (10.10, 1.02), stroke: 0.9pt + okc, mark: arrow(okc))
  content((9.52, 1.32), anchor: "center", tiny(text(fill: okc)[原语\ 替换]))
})
