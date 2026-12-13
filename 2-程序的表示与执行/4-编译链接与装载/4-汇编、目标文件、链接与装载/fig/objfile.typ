// app.o 的构成，以及三张表怎么共同描述那一条未解析的引用。
// 字节、偏移和表项都取自 ../code/build/app.o，由 ../code/test.py 钉死。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // 左边：文件的整体布局
  unit(draw, (0, 6.1), (2.5, 6.8), small[ELF 头])
  unit(draw, (0, 5.3), (2.5, 6.0), small[`.text` 25 字节], new: true)
  unit(draw, (0, 4.5), (2.5, 5.2), small[`.rela.text` 2 项], new: true)
  unit(draw, (0, 3.7), (2.5, 4.4), small[`.data` 8 字节])
  unit(draw, (0, 2.9), (2.5, 3.6), small[`.rela.data` 1 项])
  unit(draw, (0, 2.1), (2.5, 2.8), small[`.bss` 4 字节])
  unit(draw, (0, 1.3), (2.5, 2.0), small[`.symtab` 7 项], new: true)
  unit(draw, (0, 0.5), (2.5, 1.2), small[`.strtab`])
  unit(draw, (0, -0.3), (2.5, 0.4), small[节头表 11 项])
  content((1.25, -0.55), anchor: "north", small[app.o，共 1192 字节])
  line((2.5, 6.45), (3.0, 6.45), (3.0, 0.05), (2.5, 0.05), stroke: 0.7pt + ink, mark: ar)
  content((3.15, 4.25), anchor: "west", small[节头表的位置\ 记在 ELF 头里])

  // 右上：.text 里那条 call 的五个字节
  content((5.4, 6.95), anchor: "west", small[`.text` 偏移 9 开始的五个字节])
  cells(draw, 5.4, 6.1, 0.72, 0.6, ("e8", "00", "00", "00", "00"), bad: (1, 2, 3, 4))
  for k in range(5) { content((5.76 + k * 0.72, 6.05), anchor: "north", small(mono(str(9 + k)))) }
  content((9.1, 6.4), anchor: "west", small(text(fill: warn)[四个字节还是零，\ 反汇编读成跳到下一条指令]))

  // 右中：重定位表项
  content((5.4, 5.25), anchor: "west", small[`.rela.text` 的第一项])
  cells(draw, 5.4, 4.3, 1.5, 0.6, ("r_offset", "r_info", "r_addend"), hit: (0, 1, 2))
  cells(draw, 5.4, 3.7, 1.5, 0.6, ("0xa", "3 / 4", "−4"), hit: (0, 1, 2))
  content((10.0, 4.3), anchor: "west", small[符号表第 3 项，\ 类型 4 即 `R_X86_64_PLT32`])
  line((5.4, 4.6), (4.95, 4.6), (4.95, 6.4), (5.4, 6.4), stroke: 1pt + accent, mark: ab)
  content((4.85, 5.55), anchor: "east", small(text(fill: accent)[改哪里]))

  // 右下：符号表项
  content((5.4, 2.85), anchor: "west", small[`.symtab` 的第 3 项])
  cells(draw, 5.4, 2.0, 1.12, 0.6, ("st_name", "st_info", "st_shndx", "st_value", "st_size"),
    hit: (0, 2))
  cells(draw, 5.4, 1.4, 1.12, 0.6, ("\"scale\"", "GLOBAL", "UND", "0", "0"), hit: (0, 2))
  content((11.1, 1.7), anchor: "west", small(text(fill: accent)[所属节是 UND，\ 本文件没有定义]))
  line((5.4, 2.3), (4.95, 2.3), (4.95, 4.0), (5.4, 4.0), stroke: 1pt + accent, mark: ab)
  content((4.85, 3.15), anchor: "east", small(text(fill: accent)[改成谁的地址]))
  line((5.96, 1.4), (5.96, 0.85), (2.5, 0.85), stroke: 0.8pt + ink, mark: ar)
  content((4.3, 0.95), anchor: "south", small[名字的字符存在字符串表里])
})
