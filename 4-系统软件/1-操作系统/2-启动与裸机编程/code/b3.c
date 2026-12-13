/* 第 3 步：检查链接脚本安排的布局。三类全局变量各一个：
   有初值的在 .data，没初值的在 .bss，只读的在 .rodata。 */
#include "platform.h"

void heap_init(u64 mem_end);

int initialised = 0x1234;             /* .data：映像里有它的初值 */
int zeroed[256];                      /* .bss：映像里只有长度 */
const char version[] = "step 3";      /* .rodata */

extern char _image_start[], _image_end[], _data_lma[], _data_start[], _data_end[];
extern char _bss_start[], _bss_end[], _stack_top[];

int kmain(void) {
  heap_init(0x88000000UL);
  print("%s\n", version);
  print("image  %p .. %p\n", (u64)_image_start, (u64)_image_end);
  print("data   运行 %p 装载 %p 长 %lu\n",
        (u64)_data_start, (u64)_data_lma, (u64)(_data_end - _data_start));
  print("bss    %p .. %p\n", (u64)_bss_start, (u64)_bss_end);
  print("stack  %p\n", (u64)_stack_top);
  print("initialised = %x  zeroed[255] = %d\n", initialised, zeroed[255]);
  print("&initialised = %p  &zeroed = %p\n", (u64)&initialised, (u64)zeroed);
  halt(0);
  return 0;
}
