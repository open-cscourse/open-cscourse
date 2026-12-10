#include <stdio.h>
#include "sim.h"

enum { MEM_TIME = 100 };           // 访问一次主存需要的周期数

static long accesses, cycles;

void cache_access(int is_write, uint32_t addr) {
  (void)is_write; (void)addr;      // 没有缓存，读写和地址都不影响时间
  accesses++;
  cycles += MEM_TIME;
}

void report(void) {
  printf("accesses=%ld hits=0 misses=%ld hit_rate=0.0000 cycles=%ld\n", accesses, accesses, cycles);
}
