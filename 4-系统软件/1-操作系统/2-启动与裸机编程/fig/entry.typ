// 入口代码必须自己补上的几样东西。灰色的四样在任何体系结构上都要做，
// 蓝色那一样是 RISC-V 特有的：编译器默认 gp 已经指向小数据区。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let item(y, a, b) = {
    unit(draw, (0, y), (3.4, y + 0.8), small(a))
    content((3.6, y + 0.4), anchor: "west", small(b))
  }
  item(4.0, [定下入口符号], [没有人替你调用 `main`，ELF 的入口是什么由你自己定])
  item(3.1, [摆好栈指针], [第一次调用之前，`sp` 必须指向一块真正可写的内存])
  item(2.2, [清零 `.bss`], [没有初值的全局变量按 C 的规定从零开始])
  item(1.3, [搬运 `.data`], [映像待在只读存储器里时，有初值的变量要搬到可写内存])
  unit(draw, (0, 0.4), (3.4, 1.2), small[装好 `gp`], new: true)
  content((3.6, 0.8), anchor: "west", small[RISC-V 特有：编译器默认 `gp` 已经指向小数据区])
})
