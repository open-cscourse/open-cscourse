// 第 2 步：设想统计的字节来自一块内存映射的设备。状态寄存器由硬件改写，命令寄存器一写就触发动作。
// 编上 -DNOVOL 就得到去掉 volatile 的对照版本，两个版本的反汇编完全不同。
#include <stdint.h>
#include "w2.h"

#ifdef NOVOL
#define DEV
#else
#define DEV volatile
#endif

static DEV uint32_t dev_status;                // 设备写它，程序读它
static DEV uint32_t dev_cmd;                   // 程序写它，每一次写都是一条命令

void dev_kick(void) {
  dev_cmd = 0x01;                              // 叫设备开始送数据
  while (dev_status != 0xff) { }               // 等它把状态置成 0xff
  dev_cmd = 0x20;
  dev_cmd = 0x21;
  dev_cmd = 0x22;                              // 连着三条命令，一条也不能少、不能并
}
