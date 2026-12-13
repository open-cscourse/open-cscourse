// 第 5 步：var sieve: [int; 50] 在栈帧里连占五十个槽位，a[i] 的地址由一条 leaq 算出来。
// 左边的偏移量与右边的汇编都由 ../code/m5.c 对 arr.mc 实际生成。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 栈帧：50 个元素的数组加三个标量
  content((2.0, 4.8), anchor: "south", small[高地址])
  let band(y, h, label, off, new: false) = {
    rect((0, y), (4.0, y + h), stroke: 0.9pt + if new { accent } else { ink },
      fill: if new { accent.lighten(90%) } else { grey })
    content((2.0, y + h / 2), small(label))
    content((4.15, y + h / 2), anchor: "west", tiny(raw(off)))
  }
  band(4.15, 0.5, [返回地址与旧 `%rbp`], "0(%rbp)")
  band(3.6, 0.5, [槽 51　`j`], "-416(%rbp)")
  band(3.05, 0.5, [槽 50　`i`], "-408(%rbp)")
  band(0.6, 2.4, [], "", new: true)
  content((2.0, 2.55), small(text(fill: accent)[`sieve[49]`]))
  content((2.0, 1.8), small(text(fill: accent)[⋮]))
  content((2.0, 1.0), small(text(fill: accent)[`sieve[0]`]))
  content((4.15, 2.55), anchor: "west", tiny(raw("-8(%rbp)")))
  content((4.15, 1.0), anchor: "west", tiny(raw("-400(%rbp)")))
  content((2.0, 0.5), anchor: "north", small[低地址])
  // 右边：取一个元素
  content((7.0, 4.9), anchor: "north-west", small[`sieve[j]`])
  content((7.0, 4.45), anchor: "north-west", raw("  算 j，结果在 %rax\n  leaq -400(%rbp), %rcx\n  movq (%rcx,%rax,8), %rax"))
  content((7.0, 3.1), anchor: "north-west", small[`sieve[j] = 0`])
  content((7.0, 2.65), anchor: "north-west", raw("  算 j，结果在 %rax\n  leaq -400(%rbp), %rcx\n  leaq (%rcx,%rax,8), %rax\n  pushq %rax\n  算右值，结果在 %rax\n  popq %rcx\n  movq %rax, (%rcx)"))
  
})
