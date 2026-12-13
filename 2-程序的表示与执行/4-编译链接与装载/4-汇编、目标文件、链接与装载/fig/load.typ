// 装载：内核只认程序头表，按 PT_LOAD 把文件的几段映射进地址空间并定下权限，
// 文件里没有的那一截（MemSiz 比 FileSiz 多出来的部分）清零。
// 地址、权限与映射都取自 ../code/build/probe 的实测输出。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // 左：文件
  content((2.0, 5.6), anchor: "south", small[可执行文件])
  for (i, s) in ([`PT_INTERP` → `/lib64/ld-linux-x86-64.so.2`],
                 [`PT_LOAD` 偏移 0 长 0x608],
                 [`PT_LOAD` 偏移 0x1000 长 0x1fd],
                 [`PT_LOAD` 偏移 0x2000 长 0x12c],
                 [`PT_LOAD` 偏移 0x2dd8 长 0x250，内存 0x258]).enumerate() {
    unit(draw, (0, 4.9 - i * 0.72), (4.4, 5.45 - i * 0.72), small[#s], new: i > 0)
  }
  content((2.2, 1.95), anchor: "north", small[`.symtab`、`.debug_*`、节头表都在文件里，\ 但不属于任何段，一个字节也不进内存])

  // 右：地址空间
  content((9.6, 5.6), anchor: "south", small[进程的地址空间])
  for (i, s) in (("0x400000 r--p", [ELF 头与程序头表]),
                 ("0x401000 r-xp", [代码]),
                 ("0x402000 r--p", [只读数据]),
                 ("0x403000 rw-p", [数据与 GOT，末尾 8 个字节是清零的 `.bss`])).enumerate() {
    unit(draw, (6.6, 4.9 - i * 0.72), (12.6, 5.45 - i * 0.72), small[#s.at(1)], new: true)
    content((6.5, 5.18 - i * 0.72), anchor: "east", small(mono(s.at(0))))
  }
  unit(draw, (6.6, 2.02), (12.6, 2.57), small[`libc.so.6` 与 `ld-linux-x86-64.so.2` 的各段])
  unit(draw, (6.6, 1.3), (12.6, 1.85), small[堆、栈、`[vdso]`])
  content((9.6, 1.0), anchor: "north",
    small[辅助向量里 `AT_ENTRY` = 0x401090 正是 `_start`，\ 而第一条指令在 `AT_BASE` 加上动态链接器自己的入口处])
  line((4.6, 3.0), (6.4, 3.0), stroke: 1.2pt + accent, mark: ab)
  content((5.5, 3.1), anchor: "south", small(text(fill: accent)[内核按段 `mmap`]))
})
