/* 这一小节的裸机运行时，沿用“启动与裸机编程”小节攒出来的那三样平台相关的例程。
   地址都取自本机解析出的 qemu virt 设备树，各自的出处写在 dev.h 里。 */
#ifndef PLATFORM_H
#define PLATFORM_H

typedef unsigned long u64;
typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned char u8;

void putch(char ch);                  /* 输出一个字符，轮询式，各步都用它打印结果 */
void halt(int code);                  /* 终止机器，code 成为 qemu 的退出码 */
void print(const char *fmt, ...);     /* 只用 putch 写成的格式化输出 */

/* 读控制状态寄存器。cycle 在 -icount shift=0 下与执行过的指令条数同步推进，
   两次读数之差就是这一段代码占用处理器的拍数。 */
#define CSRR(name) ({ u64 v_; __asm__ volatile ("csrr %0, " #name : "=r"(v_)); v_; })
#define CSRW(name, v) __asm__ volatile ("csrw " #name ", %0" :: "r"((u64)(v)))
#define CSRS(name, v) __asm__ volatile ("csrs " #name ", %0" :: "r"((u64)(v)))

#endif
