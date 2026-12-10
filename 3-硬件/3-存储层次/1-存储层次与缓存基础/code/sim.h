// 访存记录的生产者和缓存模拟器之间的接口。
#include <stdint.h>

void cache_access(int is_write, uint32_t addr);   // 由各阶段的模拟器实现：处理一次访存
void report(void);                                // 由各阶段的模拟器实现：打印统计结果
