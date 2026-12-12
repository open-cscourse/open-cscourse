// 第 3 步：直接解释同一段 tCISC 程序，数清它发出多少条指令、取了多少字节的指令。
#include "tcisc.h"

static long bytes;                     // 取指一共取了多少字节，用来和定长编码对照

void step(void) {
  TC t = tc_decode(mem, pc);           // 先取操作码，才知道这条指令有多长
  uint32_t here = pc;
  bytes += t.len;
  pc = here + (uint32_t)t.len;
  uint32_t *r = &x[TC_REG(t.r)], *b = &x[TC_REG(t.b)];
  switch (t.op) {
    case TC_LDI: *r = (uint32_t)t.d; break;
    case TC_ADDP: *r += MEM(*b); *b += 4; break;        // 一条指令读内存、相加、推进
    case TC_ADDX: *r += MEM(*b + x[TC_REG(t.i)] * 4 + (uint32_t)t.d); break;
    case TC_ST: MEM(*b + (uint32_t)t.d) = *r; break;
    case TC_DBNZ: if (--*r) pc = here + (uint32_t)t.d; break;  // 减一、判断、跳转
    default: stop = 1; why = "halt";
  }
}

void setup(void) {
}

void dump(void) {
  printf(" fetched=%ld", bytes);
}
