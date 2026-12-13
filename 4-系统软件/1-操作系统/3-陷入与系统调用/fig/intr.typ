// 第 6 步：异步的中断与同步的陷入共用同一套保存恢复机制。
// 蓝色标出中断与 ecall 不同的那几格，其余几行两者完全一样。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((5.1, 3.75), small[来自用户态的 `ecall`])
  content((8.7, 3.75), small[打在用户程序上的计时器中断])
  content((12.3, 3.75), small[打在内核自己身上的计时器中断])
  let row(y, label, a, b, c, newb: true) = {
    content((0, y + 0.31), anchor: "west", small(label))
    unit(draw, (3.4, y), (6.8, y + 0.62), small(a))
    unit(draw, (7.0, y), (10.4, y + 0.62), small(b), new: newb)
    unit(draw, (10.6, y), (14.0, y + 0.62), small(c), new: newb)
  }
  row(3.0, [`mcause` 的值], [8], [最高位 1，低位 7], [最高位 1，低位 7])
  row(2.2, [走哪个入口], [`uservec`], [`uservec`], [`kernelvec`], newb: false)
  row(1.4, [现场存在哪里], [内核栈顶], [内核栈顶], [内核当时的栈上], newb: false)
  row(0.6, [怎么定返回地址], [`epc += 4`], [`epc` 一动不动], [`epc` 一动不动])
  row(-0.2, [谁决定它何时发生], [用户程序自己], [`mtimecmp` 到点], [`mtimecmp` 到点])
  content((0, -0.6), anchor: "north-west",
    small[实测共收到 222 次计时器中断，其中 20 次打在内核自己身上])
})
