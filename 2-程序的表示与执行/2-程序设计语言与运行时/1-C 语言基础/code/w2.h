// 第 2 步的头文件：它是几个源文件之间的合同，只放声明和类型，不放定义。
#ifndef W2_H
#define W2_H
#include <stddef.h>
#include <stdint.h>

enum { WF_NKEY = 8, WF_WMAX = 32 };            // 枚举常量是真正的编译期常量，可以当数组长度

extern const char *const wf_key[WF_NKEY];      // 定义在 w2tab.c 里，这里只是声明
extern int32_t wf_count[WF_NKEY];
extern int wf_verbose;                         // 命令行打开它，两个源文件都看得到

int wf_lookup(const char *w, size_t len);      // 外部链接：别的源文件调得到
long wf_probes(void);                          // 至今为止线性查找做了多少次键比较

void dev_kick(void);                           // 定义在 dev.c 里的设备访问例程
#endif
