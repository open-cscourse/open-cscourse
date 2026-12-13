// 交叉编译：同一份源文件交给两套工具链，编出两种指令集的目标文件。实测数字见 ../code/test.py。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  unit(draw, (0, 2.0), (2.2, 2.8), raw("demo.c"))
  unit(draw, (3.4, 3.2), (6.6, 4.0), small[`gcc`\ `x86_64-linux-gnu`])
  unit(draw, (3.4, 0.8), (6.6, 1.6), small[`riscv64-linux-gnu-gcc`\ `riscv64-linux-gnu`], new: true)
  line((2.2, 2.6), (3.0, 2.6), (3.0, 3.6), (3.4, 3.6), stroke: 1pt + accent, mark: ar)
  line((2.2, 2.2), (3.0, 2.2), (3.0, 1.2), (3.4, 1.2), stroke: 1pt + accent, mark: ar)
  unit(draw, (7.4, 3.2), (10.4, 4.0), small[`Machine: X86-64`\ 61 行汇编])
  unit(draw, (7.4, 0.8), (10.4, 1.6), small[`Machine: RISC-V`\ 90 行汇编], new: true)
  line((6.6, 3.6), (7.4, 3.6), stroke: 1pt + accent, mark: ar)
  line((6.6, 1.2), (7.4, 1.2), stroke: 1pt + accent, mark: ar)
  content((10.6, 3.6), anchor: "west", tiny[预定义宏 400 条\ 有 `__x86_64__`])
  content((10.6, 1.2), anchor: "west", tiny[预定义宏 365 条\ 有 `__riscv_xlen 64`])
  content((0, 0.5), anchor: "north-west", small[
    平台由指令集、操作系统、C 库与 ABI 共同确定，条件编译靠预定义宏认出自己在哪个平台上。])
})
