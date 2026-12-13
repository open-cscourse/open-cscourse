// 第 5 步：同一件事在本机 x86-64 Linux 上的样子。左边是寄存器约定，
// 右边是 syscall 与 sysret 各自动手改的那几个寄存器，下面是错误码的换算。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.5), anchor: "south-west", small[寄存器约定（实测自本机）])
  let reg(y, a, b) = {
    unit(draw, (0, y), (1.9, y + 0.6), small(a), new: true)
    content((2.1, y + 0.3), anchor: "west", small(b))
  }
  reg(3.8, [`rax`], [调用号，返回时装的是返回值])
  reg(3.0, [`rdi rsi rdx`], [前三个参数])
  reg(2.2, [`r10 r8 r9`], [第四到第六个参数])
  content((0, 1.9), anchor: "north-west", small[第四个参数走 `r10` 而不是函数调用约定里的 `rcx`])
  content((0, 1.5), anchor: "north-west", small[指令本身只有两个字节，编码 `0f 05`])

  content((6.4, 4.5), anchor: "south-west", small[`syscall` 与 `sysret` 各自改的寄存器])
  let op(y, a, new: false) = unit(draw, (6.4, y), (13.4, y + 0.6), small(a), new: new)
  op(3.8, [`rip` ← `IA32_LSTAR`，`rcx` ← 下一条指令的地址], new: true)
  op(3.0, [`r11` ← `rflags`，再按 `IA32_FMASK` 清掉其中几位], new: true)
  op(2.2, [进入 0 环，但 `rsp` 不动，换内核栈是软件自己的事], new: true)
  op(1.4, [`sysret` 把 `rcx` 装回 `rip`、`r11` 装回 `rflags`，回到 3 环])

  content((0, 0.75), anchor: "south-west", small[同一个请求，内核与库函数给出的回答不一样])
  unit(draw, (0, 0.0), (4.0, 0.7), small[内核返回 $-2$])
  line((4.0, 0.35), (4.7, 0.35), stroke: 1pt + ink, mark: arrow(ink))
  unit(draw, (4.7, 0.0), (9.0, 0.7), small[库函数返回 $-1$])
  line((9.0, 0.35), (9.7, 0.35), stroke: 1pt + ink, mark: arrow(ink))
  unit(draw, (9.7, 0.0), (13.4, 0.7), small[`errno` 里是 2（`ENOENT`）])
})
