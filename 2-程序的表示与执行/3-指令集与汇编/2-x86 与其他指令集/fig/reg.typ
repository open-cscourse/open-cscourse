// 寄存器的名字从 16 位长到 64 位，以及同一串字节在两种汇编语法里的写法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.105                                 // 一位画这么宽
  let x0 = 0.9
  let x1 = x0 + 64 * u

  // 上半：64 位寄存器里套着 32、16、8 位的旧名字
  content((0, 5.75), anchor: "west", small[一个 64 位寄存器里套着它在每一代上的旧名字])
  let band(y, bits, name, note, new) = {
    let x = x0 + (64 - bits) * u
    rect((x, y), (x1, y + 0.5), radius: 0.08,
      stroke: 0.9pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(88%) } else { grey })
    content(((x + x1) / 2, y + 0.25), align(center, mono(name)))
    content((x1 + 0.3, y + 0.25), anchor: "west", small(note))
  }
  band(5.0, 64, "RAX", [64 位，x86-64 新加，由 REX 前缀的 W 位选出], true)
  band(4.4, 32, "EAX", [32 位，Intel386 新加], false)
  band(3.8, 16, "AX", [16 位，8086 就有], false)
  rect((x0 + 48 * u, 3.2), (x0 + 56 * u, 3.7), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
  content((x0 + 52 * u, 3.45), align(center, mono("AH")))
  rect((x0 + 56 * u, 3.2), (x1, 3.7), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
  content((x0 + 60 * u, 3.45), align(center, mono("AL")))
  content((x1 + 0.3, 3.45), anchor: "west", small[两个 8 位的半边，写 AL 不改动高 56 位])
  content((x0, 5.53), anchor: "south-west", small[63])
  content((x1, 5.53), anchor: "south-east", small[0])
  content((0, 2.7), anchor: "north-west", box(width: 13.2cm, small[
    八个旧寄存器 RAX、RCX、RDX、RBX、RSP、RBP、RSI、RDI 的名字都是这样一层层长出来的，
    x86-64 另外新加了 R8 到 R15 八个，它们的 32、16、8 位形式写成 R8D、R8W、R8B。
    64 位模式下默认的操作数宽度仍然是 32 位，要用 64 位或者要用新加的那八个都得加 REX 前缀。]))

  // 下半：同一串字节的两种写法
  content((0, 1.5), anchor: "west", small[同一串字节，两种汇编语法把操作数写成相反的次序])
  rect((0, 0.75), (2.3, 1.25), radius: 0.08, stroke: 0.9pt + accent, fill: accent.lighten(88%))
  content((1.15, 1.0), align(center, mono("8b 04 b7")))
  content((2.6, 1.15), anchor: "west", mono("mov (%rdi,%rsi,4), %eax"))
  content((2.6, 0.85), anchor: "west", mono("mov eax, DWORD PTR [rdi+rsi*4]"))
  content((7.3, 1.15), anchor: "west", small[AT&T 语法，源在前])
  content((7.3, 0.85), anchor: "west", small[Intel 语法，目的在前])
  content((0, 0.45), anchor: "north-west", box(width: 13.2cm, small[
    两行是同一条指令，由同一台编译器分别按两种语法打印出来。AT&T 语法给寄存器加百分号、
    给立即数加美元符号，并把操作数宽度写进助记符的后缀；Intel 语法把宽度写成前置的说明。
    次序读反了，减法就做错了方向。]))
})
