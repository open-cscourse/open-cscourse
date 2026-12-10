#include "machine.h"

void step(void) {
  uint32_t inst = imem[pc / 4];       // 取指：指令取出来了，但还没有人用它
  (void)inst;
  pc = pc + 4;
}
