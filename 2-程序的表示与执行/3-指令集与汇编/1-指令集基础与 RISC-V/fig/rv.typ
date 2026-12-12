// RISC-V 的模块化命名，以及 32 个通用寄存器在应用二进制接口里的角色。
#import "common.typ": *
#show: base
#let para(body) = box(width: 13.6cm, small(body))
#canvas(length: 1cm, {
  import draw: *
  content((0, 6.0), anchor: "west", small[指令集的名字由基础部分加若干个扩展拼出来])
  let mods = (([I], [基础整数], false), ([M], [乘除], false), ([A], [原子操作], false),
              ([F], [单精度浮点], false), ([D], [双精度浮点], false),
              ([C], [压缩指令], true), ([V], [向量], true))
  unit(draw, (0, 5.1), (1.4, 5.8), align(center, [RV32\ RV64]))
  for (i, (n, d, new)) in mods.enumerate() {
    let x = 1.75 + i * 1.6
    unit(draw, (x, 5.1), (x + 1.45, 5.8), align(center, [*#n*\ #small(d)]), new: new)
  }
  content((0, 4.85), anchor: "north-west", para[
    RV32I 加上 M、A、F、D 以及控制状态寄存器与取指屏障这两个小扩展，规范把这一组合简称为 G，
    常见的写法 RV64GC 就是 64 位的 G 再加上压缩指令。基础部分定稿之后不再改动，新功能一律做成
    可选的扩展，于是小到单片机、大到服务器都可以挑自己用得着的那几样。])

  // 32 个通用寄存器
  content((0, 3.5), anchor: "west", small[32 个通用寄存器，上行是编号，下行是应用二进制接口给的名字])
  let regs = (([x0], [zero], 0.88, false), ([x1], [ra], 0.88, false), ([x2], [sp], 0.88, false),
              ([x3], [gp], 0.88, false), ([x4], [tp], 0.88, false),
              ([x5 到 x7], [t0 到 t2], 1.4, false), ([x8 到 x9], [s0 到 s1], 1.4, true),
              ([x10 到 x15], [a0 到 a5], 1.4, true), ([x16 到 x17], [a6 到 a7], 1.4, false),
              ([x18 到 x27], [s2 到 s11], 1.5, false), ([x28 到 x31], [t3 到 t6], 1.5, false))
  let x = 0
  for (n, abi, w, new) in regs {
    unit(draw, (x, 2.5), (x + w, 3.2), align(center, [#small(n)\ #small(abi)]), new: new)
    x += w + 0.1
  }
  content((0, 2.25), anchor: "north-west", para[
    x0 读出来恒为零，写进去的值被丢掉；ra 放返回地址，sp 放栈指针，a0 到 a7 传参数，这些角色由
    应用二进制接口规定而不是由指令集规定（见“程序的机器级表示”小节）。])
  content((0, 1.4), anchor: "north-west", text(fill: accent, para[
    蓝色的 x8 到 x15 是压缩指令那三位寄存器字段编得出来的八个，编译器会优先把常用的值放在这里。]))
  content((0, 0.95), anchor: "north-west", para[
    寄存器里只是一串比特，怎么解释由指令决定。算术指令一律是三地址的，第二个操作数可以换成 12 位的
    立即数；没有减立即数的指令，因为加一个负数就够了，按位取反写成与 −1 异或，所以 not 只是伪指令。])
})
