// 变长编码让取指变成串行的：不先认出这一条有多长，就不知道下一条从哪里开始。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 0.72
  // 取自 prog.c 编出来的 sum 函数开头的六个字节加两条指令
  let bytes = ("48", "85", "f6", "7e", "1b", "48", "8d", "0c", "b7", "31", "c0")
  let cut = (3, 5, 9, 11)                       // 指令边界落在第几个字节之后
  content((0, 4.9), anchor: "west", small[x86-64 的指令边界要一条一条认出来])
  for (i, b) in bytes.enumerate() {
    let x = i * bw
    rect((x, 4.1), (x + bw, 4.65), radius: 0.06, stroke: 0.8pt + ink, fill: grey)
    content((x + bw / 2, 4.375), align(center, mono(b)))
  }
  let last = 0
  for c in cut {
    line((c * bw, 3.95), (c * bw, 4.8), stroke: 1.1pt + accent)
    content(((last + c) * bw / 2, 3.9), anchor: "north",
      align(center, small(str(c - last) + " 字节")))
    last = c
  }
  content((11 * bw + 0.3, 4.375), anchor: "west", small[`test`、`jle`、`lea`、`xor`])
  content((0, 3.45), anchor: "north-west", box(width: 13.4cm, small[
    蓝线是指令边界。要知道第二条从第 4 个字节开始，必须先把第一条的前缀、REX、操作码与
    ModRM 都认过一遍；实测这段程序平均要读进 2.38 个字节才定得出一条指令有多长，
    而这条指令平均也只有 2.65 个字节。取指因此是串行的，n 条指令的边界要 n 步才定得下来。]))

  content((0, 2.2), anchor: "west", small[RISC-V 的指令边界事先就知道])
  for k in (0, 1) {
    let x = 4 * k * bw
    rect((x, 1.4), (x + 4 * bw, 1.95), radius: 0.06, stroke: 0.8pt + ink, fill: grey)
    for i in (1, 2, 3) {
      line((x + i * bw, 1.4), (x + i * bw, 1.52), stroke: 0.6pt + ink)
      line((x + i * bw, 1.83), (x + i * bw, 1.95), stroke: 0.6pt + ink)
    }
    content((x + 2 * bw, 1.675), align(center, small[一条 32 位指令]))
  }
  for c in (0, 4, 8) { line((c * bw, 1.25), (c * bw, 2.1), stroke: 1.1pt + accent) }
  content((2 * bw, 1.2), anchor: "north", align(center, small[4 字节]))
  content((6 * bw, 1.2), anchor: "north", align(center, small[4 字节]))
  content((8 * bw + 0.3, 1.675), anchor: "west",
    small[每 4 个字节一条，一次取一整行就能同时译好几条])
  content((0, 0.75), anchor: "north-west", box(width: 13.4cm, small[
    这件事在硬件里的代价很具体。x86 的处理器要用一组并行的长度判定逻辑，
    对取回来的一行字节同时试着从每个位置开始认，再挑出真正的边界；
    它们还把译码的结果缓存起来，循环第二次跑过同一段代码时就不必重新认一遍长度。]))
})
