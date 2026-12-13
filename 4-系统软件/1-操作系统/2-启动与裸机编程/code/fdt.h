/* 设备树里问出来的那几样东西。硬件长什么样是问出来的，不是猜出来的。 */
#ifndef FDT_H
#define FDT_H
#include "platform.h"

struct machine {
  u64 mem_base, mem_size;     /* /memory 节点的 reg */
  u64 uart, uart_size;        /* 控制台串口的寄存器窗口 */
  u64 uart_clock;             /* 串口的输入时钟，算分频值要用 */
  u64 test;                   /* 复位设备 */
  u64 rsv_base, rsv_end;      /* /reserved-memory：固件给自己留下的那一段 */
  u64 ncpu;                   /* /cpus 下的 cpu 节点个数 */
  u64 timebase;               /* /cpus 的 timebase-frequency */
  const char *model;          /* 根节点的 model */
  const char *stdout_path;    /* /chosen 的 stdout-path */
};

int fdt_scan(const void *dtb, struct machine *m);   /* 成功返回设备树的总长度 */

#endif
