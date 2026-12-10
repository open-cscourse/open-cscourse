// 访存记录的生产者和缓存模拟器之间的接口。
#include <stdint.h>
#include <stdlib.h>

typedef struct {
  int core;           // 发出这次访存的核的编号
  int is_write;       // 1 表示写，0 表示读
  uint32_t addr;      // 被访问的字节地址
  uint32_t pc;        // 发出这次访存的那条指令的地址
  int dep;            // 为 1 表示这次访存的地址要用到上一次访存读出的数据
} Access;

// 地址空间里从 SPM_BASE 开始的 SPM_SIZE 字节是便笺存储而不是主存（本小节靠后才用到）
#define SPM_BASE 0x80000000u
#define SPM_SIZE (32 * 1024)

void sim_init(void);                  // 由各阶段的模拟器实现：读取参数，初始化缓存
void cache_access(const Access *a);   // 由各阶段的模拟器实现：处理一次访存
void report(void);                    // 由各阶段的模拟器实现：打印统计结果

// 从环境变量读取一个整数参数，没有设置时用默认值
static inline int param(const char *name, int def) {
  const char *s = getenv(name);
  return s ? atoi(s) : def;
}
