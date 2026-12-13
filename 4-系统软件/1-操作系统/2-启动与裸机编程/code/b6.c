/* 第 6 步：一个最小的内核。它问清这台机器的样子、把串口配好、报出内存布局，
   然后干净地停机。再往下要做的是特权级与陷入。 */
#include "fdt.h"

void uart_init(u64 base, u32 clock, u32 baud);
void test_init(u64 base);
void heap_init(u64 mem_end);

extern char _image_start[], _image_end[], _bss_start[], _bss_end[], _stack_top[];

static struct machine m;                            /* 在 .bss 里，入口已经清零 */

int kmain(u64 hartid, u64 dtb) {
  int size = fdt_scan((const void *)dtb, &m);
  if (!size) halt(1);                              /* 问不出硬件的样子就没法往下走 */
  uart_init(m.uart, m.uart_clock, 115200);
  test_init(m.test);
  u64 free_start = (u64)_image_end;
  if (m.rsv_end > free_start) free_start = m.rsv_end;
  heap_init(m.mem_base + m.mem_size);
  heap.start = (void *)((free_start + 15) & ~15UL);

  print("启动 hart %lu，设备树 %p 共 %d 字节\n", hartid, dtb, size);
  print("机器 %s，%lu 个 hart，时基 %lu Hz\n", m.model, m.ncpu, m.timebase);
  print("内存 %p .. %p\n", m.mem_base, m.mem_base + m.mem_size);
  print("  固件保留 %p .. %p\n", m.rsv_base, m.rsv_end);
  print("  内核映像 %p .. %p\n", (u64)_image_start, (u64)_image_end);
  print("  其中 bss %p .. %p，栈顶 %p\n", (u64)_bss_start, (u64)_bss_end, (u64)_stack_top);
  print("  可用堆区 %p .. %p 共 %lu MiB\n",
        (u64)heap.start, (u64)heap.end, ((u64)heap.end - (u64)heap.start) >> 20);
  print("串口 %p，输入时钟 %lu Hz，分频 %lu\n", m.uart, m.uart_clock, m.uart_clock / (16 * 115200));
  char *p = malloc(4096);
  print("第一次分配得到 %p\n", (u64)p);
  print("最小系统到此为止，下一步是特权级与陷入。\n");
  halt(0);
  return 0;
}
