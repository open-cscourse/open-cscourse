// 多核缓存模拟器的接口。每个核有一个私有缓存，所有核共享总线和主存。
// 与 3.3.1 的区别是这里要保存数据的值，因为一致性问题表现为某个核读到了错误的值。
#include <stdint.h>

#ifndef CORES
#define CORES 2                            // 核数，编译时可以用 -DCORES=8 改写
#endif
enum { MEM_WORDS = 1 << 14 };              // 主存共 16384 个 32 位字，即 64 KiB

uint32_t core_load(int core, uint32_t addr);                 // 核 core 读 addr 处的一个字
void core_store(int core, uint32_t addr, uint32_t value);    // 核 core 向 addr 处写一个字
void report(void);                                           // 打印统计结果
