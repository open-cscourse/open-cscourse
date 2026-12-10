#include "machine.h"

void step(void) {
  uint32_t inst = imem[pc / 4];       // 取出指令，但暂时还没有部件使用它
  (void)inst;
  pc = pc + 4;
}
