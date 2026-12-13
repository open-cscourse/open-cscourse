/* 第 5 步：不再把 0x10000000 写死，而是从固件交来的设备树里问出来。 */
#include "fdt.h"

void heap_init(u64 mem_end);

static struct machine m;                 /* 放在 .bss 里，入口已经把它清零了 */

int kmain(u64 hartid, u64 dtb) {
  int size = fdt_scan((const void *)dtb, &m);
  heap_init(0x88000000UL);
  print("设备树 %p 共 %d 字节\n", dtb, size);
  print("model        %s\n", m.model);
  print("stdout-path  %s\n", m.stdout_path);
  print("内存         %p 长 %lu MiB\n", m.mem_base, m.mem_size >> 20);
  print("串口         %p 窗口 %lu 字节\n", m.uart, m.uart_size);
  print("复位设备     %p\n", m.test);
  print("固件保留     %p .. %p\n", m.rsv_base, m.rsv_end);
  print("hart 数      %lu，时基 %lu Hz，本 hart %lu\n", m.ncpu, m.timebase, hartid);
  halt(0);
  return 0;
}
