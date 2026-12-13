/* 内核的布局。最后那一段 _dma_start 起的 64 KiB 不进 .bss，留给设备自己读写：
   第 2 步的虚拟队列和数据缓冲区都安放在那里。 */
OUTPUT_ARCH(riscv)
ENTRY(_start)

SECTIONS {
  . = 0x80000000;
  _image_start = .;
  .text : { *(.text.entry) *(.text .text.*) }
  .rodata : { *(.rodata .rodata.*) *(.srodata .srodata.*) }
  . = ALIGN(8);
  .data : { *(.data .data.*) *(.sdata .sdata.*) }
  PROVIDE(__global_pointer$ = ADDR(.data) + 0x800);

  .bss (NOLOAD) : {
    . = ALIGN(8);
    _bss_start = .;
    *(.sbss .sbss.*) *(.bss .bss.*) *(COMMON)
    . = ALIGN(16);
    . += 16K;
    _stack_top = .;
    _bss_end = .;
  }

  . = ALIGN(4096);
  _dma_start = .;                 /* 设备要直接读写的那块内存，按页对齐 */
  . += 64K;
  _dma_end = .;
  _image_end = .;
  _end = .;

  /DISCARD/ : { *(.eh_frame*) *(.riscv.attributes) *(.comment) *(.note*) }
}
