// 第 2 步：同一个轮询循环，加不加 volatile，gcc 14.2.0 在 -O2 下编出来完全是两样东西。
// 两段反汇编由 ../code/test.py 从 ../code/dev.c 的目标文件里读出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let asm(x, y, w, title, lines, c) = {
    rect((x, y), (x + w, y + 0.5 + lines.len() * 0.34), stroke: 0.8pt + c, fill: white)
    content((x + 0.15, y + 0.3 + lines.len() * 0.34), anchor: "north-west",
      small(text(fill: c, title)))
    for (k, l) in lines.enumerate() {
      content((x + 0.25, y + 0.1 + (lines.len() - 1 - k) * 0.34), anchor: "south-west", mono(l))
    }
  }
  asm(0, 0.5, 6.0, [加上 #mono("volatile") 的八条指令], (
    "movl $0x1,dev_cmd(%rip)",
    "mov  dev_status(%rip),%eax",
    "cmp  $0xff,%eax",
    "jne  上一条",
    "movl $0x20,dev_cmd(%rip)",
    "movl $0x21,dev_cmd(%rip)",
    "movl $0x22,dev_cmd(%rip)",
    "ret",
  ), accent)
  content((0, 0.35), anchor: "north-west", small(text(fill: accent)[
    每一轮都真的去读一次状态寄存器，\ 三次写命令一次不少、次序不变]))

  asm(7.3, 2.2, 5.3, [去掉 #mono("volatile") 只剩一条], ("jmp 本条",), warn)
  content((7.3, 2.05), anchor: "north-west", small(text(fill: warn)[
    编译器推断：刚写进去的是 #mono("0x01")，\
    没有别人会改它，所以循环条件恒真，\
    后面三条命令永远执行不到，删掉；\
    循环里那次读也不必再做，原地死循环。]))
})
