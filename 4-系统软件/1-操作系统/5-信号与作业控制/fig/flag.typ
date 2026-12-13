// 第 3 步：处理函数与主程序共享状态的两种坏法。左边是裸标志被提到寄存器里，
// 右边是一对必须同时更新的变量被看到中间状态。汇编与实测结果均来自 ../code/s3.c。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：标志被提到寄存器
  content((0, 5.3), anchor: "north-west", small[*标志被提到寄存器里*])
  unit(draw, (0, 4.1), (3.2, 4.8), tiny[`while (!plain_flag)` \ 编译到 `-O0`])
  unit(draw, (0, 2.9), (3.2, 3.6), tiny[同一行代码\ 编译到 `-O2`], bad: true)
  content((3.4, 4.45), anchor: "west", tiny(raw(
    "cmpl $0, plain_flag(%rip)\njne  .L30\njmp  .L17     # 每轮都重新读", lang: "asm")))
  content((3.4, 3.25), anchor: "west", tiny(raw(
    "cmpl $0, plain_flag(%rip)   # 循环之外读一次\n.L17: jmp .L17              # 循环体里只剩跳转",
    lang: "asm")))
  content((0, 2.65), anchor: "north-west", box(width: 7.4cm, tiny[
    实测 `-O0` 下主循环正常退出，`-O1` 与 `-O2` 下它永远出不来。
    把标志改成 `volatile sig_atomic_t`，三个优化级别就都对了。]))
  // 右：一对变量的中间状态
  content((8.4, 5.3), anchor: "north-west", small[*一对变量被看到中间状态*])
  let x = 8.4
  unit(draw, (x, 4.1), (x + 2.0, 4.8), tiny[`count += 1`])
  unit(draw, (x + 2.4, 4.1), (x + 4.4, 4.8), tiny[`total += 10`])
  line((x + 2.0, 4.45), (x + 2.4, 4.45), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x + 2.2, 4.1), (x + 2.2, 3.5), stroke: 0.9pt + warn, mark: arrow(warn))
  unit(draw, (x + 0.7, 2.8), (x + 3.7, 3.5), tiny[处理函数在这里插进来\ 读到 (1, 0)], bad: true)
  content((x, 2.55), anchor: "north-west", box(width: 5.0cm, tiny[
    不变式是 `total` 恒等于 `count` 的十倍，处理函数却看见 `count` 已经加过而
    `total` 还没有。在这两行外面把 SIGUSR1 屏蔽起来，它看到的就是 (1, 10)。]))
})
