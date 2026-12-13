// 第 1 步：内核怎样把一个处理函数插进用户程序。左边是用户栈，内核在被打断的那一帧
// 下面造出信号帧，处理函数在它下面执行；右边是这五步的次序。
// 两个栈帧相距 2000 字节由 ../code/s1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 用户栈，从上往下生长
  let x = 0.9
  let w = 3.2
  unit(draw, (x, 4.0), (x + w, 4.7), tiny[main 的栈帧\ 局部变量 frame])
  unit(draw, (x, 2.9), (x + w, 3.9),
    tiny[*信号帧*\ 被打断那条指令的地址、\ 全部寄存器、原来的屏蔽字], new: true)
  unit(draw, (x, 2.1), (x + w, 2.8), tiny[handler 的栈帧\ 局部变量 here], new: true)
  line((x - 0.3, 4.7), (x - 0.3, 2.1), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x - 0.45, 3.4), anchor: "east", tiny[栈\ 向\ 下\ 生\ 长])
  line((x + w + 0.2, 4.35), (x + w + 0.2, 2.45), stroke: 0.8pt + accent, mark: both(accent))
  content((x + w + 0.3, 3.4), anchor: "west", tiny(text(fill: accent)[实测\ 相距\ 2000\ 字节]))
  // 五步的次序
  let t = 5.9
  let steps = (
    [主程序执行到 `raise(SIGUSR1)`],
    [内核在用户栈上造出信号帧，并把它\ 加进屏蔽字],
    [控制转到 handler，它在同一个栈上\ 接着往下用],
    [handler 返回到内核安排好的跳板，\ 跳板调 `sigreturn`],
    [内核按信号帧还原寄存器与屏蔽字，\ 主程序从下一条指令接着走],
  )
  for (i, body) in steps.enumerate() {
    let y = 4.7 - i * 0.62
    let fresh = i > 0 and i < 4
    circle((t, y - 0.18), radius: 0.16,
      fill: if fresh { accent.lighten(80%) } else { grey },
      stroke: 0.7pt + if fresh { accent } else { ink })
    content((t, y - 0.18), tiny[#(i + 1)])
    content((t + 0.28, y - 0.18), anchor: "west", tiny(body))
    if i < 4 { line((t, y - 0.35), (t, y - 0.46), stroke: 0.7pt + ink, mark: arrow(ink)) }
  }
  content((0.0, 1.55), anchor: "north-west", box(width: 13.8cm, small[
    处理函数默认就在被打断的那个栈上接着往下用。换到一块单独的备用信号栈要靠
    `sigaltstack` 加上 `SA_ONSTACK`，栈溢出引发的 SIGSEGV 只有换过去之后才处理得了。]))
})
