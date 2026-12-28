// 1.2.4 软件断点指令覆写、陷入、回退恢复与单步重装四步状态机闭环。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 6.30
  let h = 2.08
  let xL = 0.0
  let xR = 7.82   // 7.82 + 6.30 = 14.12 cm
  let yT = 3.35
  let yB = 0.30

  // 步骤 1：左上
  unit(draw, (xL, yT), (xL + bw, yT + h),
    align(center)[*步骤 1  保存原字节并覆写陷阱指令*\
      #v(2pt)
      #tiny[调试器调用 `ptrace` 读取目标地址 `0x401020` 机器码 \ 将原指令首字节 `0x55`（如 `push rbp`）存入断点表 \ 随即将该字节覆写为单字节陷阱指令 `0xCC`（x86 `INT 3`）]],
    new: true, w: 0.9pt)

  // 1 -> 2 箭头
  line((xL + bw + 0.04, yT + h / 2), (xR - 0.04, yT + h / 2),
    stroke: 0.9pt + accent, mark: arrow(accent))
  content(((xL + bw + xR) / 2, yT + h / 2 + 0.32), anchor: "center",
    tiny(text(fill: accent)[放行运行]))

  // 步骤 2：右上
  unit(draw, (xR, yT), (xR + bw, yT + h),
    align(center)[*步骤 2  命中陷阱并投递 `SIGTRAP`*\
      #v(2pt)
      #tiny[子进程取指执行 `0x401020` 处的 `0xCC` 触发断点异常 \ 硬件将程序计数器 `PC` 推进至下一字节 `0x401021` \ 内核暂停子进程并通过 `waitpid` 唤醒父进程调试器]],
    bg: warn.lighten(90%), c: warn, w: 0.9pt)

  // 2 -> 3 箭头（右侧向下）
  line((xR + bw / 2, yT - 0.04), (xR + bw / 2, yB + h + 0.04),
    stroke: 0.9pt + warn, mark: arrow(warn))
  content((xR + bw / 2 + 0.18, (yT + yB + h) / 2), anchor: "west",
    tiny(text(fill: warn)[捕获停止信号]))

  // 步骤 3：右下
  unit(draw, (xR, yB), (xR + bw, yB + h),
    align(center)[*步骤 3  回退 `PC` 并恢复原指令字节*\
      #v(2pt)
      #tiny[调试器将子进程寄存器 `PC` 减 1 回退至 `0x401020` \ 把断点表保存的原首字节 `0x55` 写回 `0x401020` \ 此时用户可交互检查栈帧、局部变量与真实反汇编]],
    new: false, w: 0.9pt)

  // 3 -> 4 箭头（底部向左）
  line((xR - 0.04, yB + h / 2), (xL + bw + 0.04, yB + h / 2),
    stroke: 0.9pt + ink, mark: arrow(ink))
  content(((xL + bw + xR) / 2, yB + h / 2 + 0.32), anchor: "center",
    tiny[继续运行])

  // 步骤 4：左下
  unit(draw, (xL, yB), (xL + bw, yB + h),
    align(center)[*步骤 4  硬件单步执行与断点重装*\
      #v(2pt)
      #tiny[调用 `PTRACE_SINGLESTEP` 仅单步执行原指令 \ 捕获单步陷阱后写回 `0xCC` 重新装填断点 \ 最后调用 `PTRACE_CONT` 恢复子进程全速运行]],
    bg: ok_col.lighten(90%), c: ok_col, w: 0.9pt)

  // 4 -> 1 闭环箭头（左侧向上）
  line((xL + bw / 2, yB + h + 0.04), (xL + bw / 2, yT - 0.04),
    stroke: 0.9pt + ok_col, mark: arrow(ok_col))
  content((xL + bw / 2 + 0.18, (yT + yB + h) / 2), anchor: "west",
    tiny(text(fill: ok_col)[下次循环仍可命中]))
})
