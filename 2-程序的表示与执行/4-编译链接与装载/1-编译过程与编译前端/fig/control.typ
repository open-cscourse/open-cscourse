// 第 4 步：if 与 while 各自翻译成哪几条跳转。蓝色是编译器自己生成的标签。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  // 左：if
  content((0, 5.4), anchor: "north-west", small[*条件*])
  content((0, 4.95), anchor: "north-west", raw("if (cond) { A } else { B }"))
  content((0, 4.35), anchor: "north-west", raw("    算 cond，结果在 %rax\n    cmpq $0, %rax\n    je .Lelse0\n    A 的代码\n    jmp .Lend0\n.Lelse0:\n    B 的代码\n.Lend0:"))
  // 右：while
  content((5.6, 5.4), anchor: "north-west", small[*循环*])
  content((5.6, 4.95), anchor: "north-west", raw("while (cond) { A }"))
  content((5.6, 4.35), anchor: "north-west", raw(".Lbegin1:\n    算 cond，结果在 %rax\n    cmpq $0, %rax\n    je .Lend1\n    A 的代码\n    jmp .Lbegin1\n.Lend1:"))
  // 回边
  line((5.45, 2.80), (5.15, 2.80), (5.15, 4.21), (5.45, 4.21), stroke: 0.9pt + accent, mark: ar)
  content((5.05, 3.5), anchor: "east", tiny(text(fill: accent)[回边]))
})
