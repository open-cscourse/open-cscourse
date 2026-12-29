// 5.2.5 反汇编内层循环三要素核验法与跨代微结构经验式自动调优闭环。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半图: 反汇编三要素核验
  rect((0, 0.15), (8.55, 7.60), radius: 0.14, fill: grey.lighten(55%), stroke: 0.85pt + ink)
  content((4.28, 7.14), anchor: "center", small[反汇编内层循环 `.L3` 三要素核验])

  rect((0.28, 5.02), (8.27, 6.72), radius: 0.12, fill: white, stroke: 0.75pt + ink)
  content((0.46, 5.87), anchor: "west",
    align(left)[#tiny[`.L3:`\
      `vfmadd231pd (%rdi,%rax), %ymm8, %ymm0`\
      `vfmadd231pd 32(%rdi,%rax), %ymm8, %ymm1`\
      `add $64, %rax; cmp %rdx, %rax; jne .L3`]])

  boxnode(draw, (0.28, 3.55), (8.27, 4.72),
    tiny(text(fill: okcol)[1. 助记符后缀：`pd`/`ps` 打包向量，忌 `sd`/`ss` 标量]),
    bg: okcol.lighten(92%), c: okcol)

  boxnode(draw, (0.28, 2.00), (8.27, 3.17),
    tiny(text(fill: accent)[2. 目的寄存器：`%ymm0..7` 独立环，忌单寄存器串行]),
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (0.28, 0.45), (8.27, 1.62),
    tiny(text(fill: bad)[3. 栈指针访存：循环零 `(%rsp)` 读写，忌栈溢出]),
    bg: bad.lighten(92%), c: bad)

  // 右半图: 经验式自动调优闭环
  rect((8.72, 0.15), (17.92, 7.60), radius: 0.14, fill: purple.lighten(95%), stroke: 0.85pt + purple)
  content((13.32, 7.14), anchor: "center", small(text(fill: purple)[经验式自动调优闭环（ATLAS / FFTW）]))

  boxnode(draw, (9.02, 5.10), (13.17, 6.58),
    tiny[参数化代码生成器\ 枚举 $W$、展开 $u$ 与 $k$], bg: white, c: purple)
  boxnode(draw, (13.62, 5.10), (17.62, 6.58),
    tiny[目标机编译与计时\ 计数器实测稳态 CPE], bg: white, c: purple)
  boxnode(draw, (9.37, 3.30), (17.27, 4.55),
    tiny[搜索反馈淘汰溢出与流水停顿变体], bg: purple.lighten(87%), c: purple)

  line((13.17, 5.84), (13.62, 5.84), stroke: 0.85pt + purple, mark: arrow(purple))
  line((15.62, 5.10), (14.62, 4.55), stroke: 0.85pt + purple, mark: arrow(purple))
  line((12.02, 4.55), (11.07, 5.10), stroke: 0.85pt + purple, mark: arrow(purple))

  boxnode(draw, (9.02, 0.45), (13.17, 2.75),
    tiny[一代核（16 寄存器）\ 锁定 $W=4, k=8$\ 达 48.0 G/s 避溢出], bg: white, c: accent)
  boxnode(draw, (13.47, 0.45), (17.62, 2.75),
    tiny[二代核（32 寄存器）\ 升至 $W=8, k=10$\ 达 96.0 G/s 满吞吐], bg: white, c: okcol)
})
