/* 内核的布局，比上一小节多出最后那一段：用户程序的代码、数据和栈被单独放在
   一块 4 KiB 对齐的区间里，第 2 步把物理内存保护的窗口正好开在这个区间上。 */
OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS {
  . = 0x80000000;
  _image_start = .;
  .text : {
    *(.text.entry)                  /* 入口必须是映像的第一个字节 */
    *(.text .text.*)
  }
  .rodata : { *(.rodata .rodata.*) *(.srodata .srodata.*) }
  . = ALIGN(8);
  .data : { *(.data .data.*) *(.sdata .sdata.*) }
  PROVIDE(__global_pointer$ = ADDR(.data) + 0x800);

  .bss (NOLOAD) : {
    . = ALIGN(8);
    _bss_start = .;
    *(.sbss .sbss.*) *(.bss .bss.*) *(COMMON)
    . = ALIGN(16);
    _stack_bottom = .;
    . += 16K;
    _stack_top = .;                 /* 内核栈 */
    _bss_end = .;
  }

  . = ALIGN(4096);
  _user_start = .;                  /* 用户程序的区间，PMP 的窗口就是它 */
  .user : {
    *(.user.text)
    *(.user.rodata)             /* 用户程序的字符串也必须住在窗口里面 */
    *(.user.data)
    . = ALIGN(16);
    _user_stack_bottom = .;
    . += 4K;
    _user_stack_top = .;            /* 用户栈，与内核栈不是同一块内存 */
  }
  . = ALIGN(4096);
  _user_end = .;

  _image_end = .;
  _end = .;                         /* 堆区从这里开始 */

  /DISCARD/ : { *(.eh_frame*) *(.riscv.attributes) *(.comment) *(.note*) }
}
