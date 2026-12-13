// 第 4 步：一个栈帧的布局（左）与表达式求值时临时值怎样压在帧顶（右）。
// 左边是 fib_iter 的帧，5 个槽位占 40 字节，取 16 的倍数后 subq $48。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cell(y, h, label, off, new: false) = {
    rect((0, y), (3.0, y + h), stroke: 0.9pt + if new { accent } else { ink },
      fill: if new { accent.lighten(90%) } else { grey })
    content((1.5, y + h / 2), small(label))
    if off != none { content((3.15, y + h / 2), anchor: "west", tiny(raw(off))) }
  }
  content((1.5, 5.25), anchor: "south", small[高地址])
  cell(4.6, 0.55, [调用者压入的返回地址], "8(%rbp)")
  cell(4.05, 0.55, [旧的 `%rbp`], "0(%rbp)")
  cell(3.5, 0.55, [槽 0　形参 `n`], "-8(%rbp)")
  cell(2.95, 0.55, [槽 1　`a`], "-16(%rbp)")
  cell(2.4, 0.55, [槽 2　`b`], "-24(%rbp)")
  cell(1.85, 0.55, [槽 3　`i`], "-32(%rbp)")
  cell(1.3, 0.55, [槽 4　`t`], "-40(%rbp)")
  cell(0.75, 0.55, [对齐用的填充], "-48(%rbp)　←　%rsp")
  cell(0.2, 0.55, [`pushq` 压入的临时值], none, new: true)
  content((1.5, 0.1), anchor: "north", small[低地址])
  line((-0.15, 4.6), (-0.15, 0.75), stroke: 0.9pt + accent,
    mark: (start: ">", end: ">", fill: accent, scale: 0.5))
  content((-0.3, 2.6), anchor: "east", tiny[`subq`\ `$48,`\ `%rsp`])
  // 右边：求值 n * fact(n - 1)
  content((5.2, 5.3), anchor: "north-west", small[`return fib(n - 1) + fib(n - 2);`])
  content((5.2, 4.85), anchor: "north-west", raw("  movq $2, %rax        # 右边的 fib(n - 2)\n  pushq %rax\n  movq -8(%rbp), %rax\n  popq %rcx\n  subq %rcx, %rax\n  pushq %rax\n  popq %rdi\n  call fib\n  pushq %rax           # 右边的结果压住\n  ...                  # 左边的 fib(n - 1)\n  subq $8, %rsp        # 压了一个，补齐到 16\n  call fib\n  addq $8, %rsp\n  popq %rcx\n  addq %rcx, %rax"))
})
