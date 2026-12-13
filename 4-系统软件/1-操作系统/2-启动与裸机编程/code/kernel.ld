/* 第 3 步：自己安放每一个节。BASE 由命令行上的 -Wl,--defsym 给出，
   DATA_RUN 让有初值的数据在别处运行、却仍然跟在只读部分后面装载。 */
OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS {
  . = BASE;
  _image_start = .;
  .text : {
    *(.text.entry)                  /* 入口必须是映像的第一个字节 */
    *(.text .text.*)
  }
  .rodata : { *(.rodata .rodata.*) *(.srodata .srodata.*) }
  . = ALIGN(8);
  _data_lma = .;                    /* 有初值的数据在映像里待着的位置 */

  .data DATA_RUN : AT(_data_lma) {
    _data_start = .;                /* 它运行时应当在的位置 */
    *(.data .data.*)
    *(.sdata .sdata.*)
    _data_end = .;
  }

  /* RISC-V 的小数据区通过 gp 寻址，gp 指向这一段的中间，由入口代码装进去。 */
  PROVIDE(__global_pointer$ = _data_start + 0x800);

  .bss (NOLOAD) : {
    . = ALIGN(8);
    _bss_start = .;
    *(.sbss .sbss.*)
    *(.bss .bss.*)
    *(COMMON)
    . = ALIGN(16);
    _stack_bottom = .;
    . += 16K;                       /* 栈也由脚本划出来，不必在汇编里开数组 */
    _stack_top = .;
    _bss_end = .;
  }
  _image_end = .;
  _end = .;                         /* 传统名字，堆区从这里开始 */

  /DISCARD/ : { *(.eh_frame*) *(.riscv.attributes) *(.comment) *(.note*) }
}
