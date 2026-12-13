// 同一份内容的两个视角：可重定位文件按节组织、给链接器看，
// 可执行文件按段组织、给装载器看。地址取自 ../code/build/dynprog。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // 左：节的视角
  content((2.0, 5.5), anchor: "south", [可重定位文件按节组织])
  for (i, s) in (("`.text`", "代码"), ("`.rodata`", "只读数据"), ("`.data`", "有初值的数据"),
                 ("`.bss`", "没初值的数据"), ("`.symtab`", "符号表"),
                 ("`.rela.text`", "重定位表"), ("`.debug_*`", "调试信息")).enumerate() {
    unit(draw, (0, 4.8 - i * 0.68), (4.0, 5.4 - i * 0.68),
      small[#s.at(0) #h(0.3em) #s.at(1)], new: i < 4)
  }
  content((2.0, -0.05), anchor: "north", small[节头表描述每个节的名字、\ 大小、属性与在文件里的位置])

  // 右：段的视角
  content((9.6, 5.5), anchor: "south", [可执行文件按段组织])
  for (i, s) in (("只读", "`R`", "0x400000", "ELF 头、程序头表、动态符号表"),
                 ("代码", "`R E`", "0x401000", "`.init .plt .text .fini`"),
                 ("只读数据", "`R`", "0x402000", "`.rodata .eh_frame`"),
                 ("可写数据", "`RW`", "0x403dd8", "`.data .bss .got .dynamic`")).enumerate() {
    unit(draw, (6.0, 4.46 - i * 0.9), (13.2, 5.26 - i * 0.9),
      small[#s.at(3)], new: true)
    content((5.9, 4.86 - i * 0.9), anchor: "east", small[#s.at(2) #h(0.3em) #s.at(1)])
  }
  unit(draw, (6.0, 0.3), (13.2, 0.9), small[`.symtab`、`.debug_*` 等不进任何段，不装载])
  content((9.6, -0.05), anchor: "north",
    small[程序头表给出每一段的文件偏移、虚拟地址、权限，\ 以及文件里的字节数与内存里的字节数])

  // 中间的箭头
  line((4.2, 1.5), (5.6, 1.5), stroke: 1.2pt + accent, mark: ab)
  content((4.9, 1.6), anchor: "south", small(text(fill: accent)[链接]))
})
