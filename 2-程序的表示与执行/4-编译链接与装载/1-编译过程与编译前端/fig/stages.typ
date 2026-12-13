// 第 0 步：一个 17 行的 C 文件走完 gcc 的四个阶段，每一步的产物都实地量过。
// 数字由 ../code/test.py 在本机的 gcc 14.2.0 与 glibc 头文件上测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  let xs = (0.0, 2.9, 5.8, 8.7, 11.6)
  let files = (
    [`demo.c`\ 17 行\ 290 字节],
    [`demo.i`\ 1934 行\ 48753 字节],
    [`demo.s`\ 61 行\ 1032 字节],
    [`demo.o`\ 13 个节表项\ 1536 字节],
    [`demo`\ 31 个节表项\ 15992 字节],
  )
  for (i, f) in files.enumerate() {
    unit(draw, (xs.at(i), 1.5), (xs.at(i) + 2.3, 3.0), small(align(center, f)),
      new: i > 0)
  }
  let tools = (
    [预处理\ `gcc -E`\ `cpp`],
    [编译\ `gcc -S`\ `cc1`],
    [汇编\ `gcc -c`\ `as`],
    [链接\ `gcc`\ `ld`],
  )
  for (i, t) in tools.enumerate() {
    let x = xs.at(i) + 2.3
    line((x, 2.25), (x + 0.6, 2.25), stroke: 1pt + accent, mark: ar)
    content((x + 0.3, 1.4), anchor: "north", tiny(align(center, text(fill: accent, t))))
  }
  // 各步做了什么
  let notes = (
    [展开 57 个文件\ 替换宏、删注释],
    [切记号、建语法树\ 查类型、生成代码],
    [一条指令一串字节\ 留下符号与重定位],
    [合并各节、定地址\ 填上 printf 的位置],
  )
  for (i, n) in notes.enumerate() {
    content((xs.at(i) + 2.6, 3.15), anchor: "south", tiny(align(center, n)))
  }
})
