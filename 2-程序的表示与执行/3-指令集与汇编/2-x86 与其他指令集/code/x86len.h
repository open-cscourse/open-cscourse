// 各步共用的定义。本小节的解码器只回答“这条指令占多少字节”，并把这些字节分解成
// 前缀、REX、操作码、ModRM、SIB、位移与立即数七段，不解释指令的语义。
#ifndef X86LEN_H
#define X86LEN_H
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
  int prefix, rex, opcode, modrm, sib, disp, imm;  // 七段各占多少字节
  int len;                                         // 七段之和，也就是这条指令的长度
  int mod, reg, rm;                                // ModRM 的三个字段，没有 ModRM 时为 -1
  int op1, op2;                                    // 操作码的第一个字节与第二个字节
  const char *why;                                 // 解不出长度时说明原因
} Inst;

// 操作码的属性，决定它后面还要读几个字节
#define OPM  0x01   // 操作码后面跟一个 ModRM 字节
#define OPI1 0x02   // 1 字节立即数
#define OPIZ 0x04   // 立即数随操作数宽度，默认 4 字节，有 66 前缀时 2 字节
#define OPIV 0x08   // 同 OPIZ，但 REX.W 为 1 时是 8 字节，只有 b8 到 bf 这一族
#define OPI2 0x10   // 固定 2 字节立即数
#define OPI3 0x20   // 2 字节加 1 字节立即数，只有 enter
#define OPNO 0x40   // 这个编码在 64 位模式下不是指令

// 以 0f 转义的两字节操作码，绝大多数带 ModRM 而不带立即数，下面列出的是例外。
static inline uint8_t two_byte_attr(uint8_t b) {
  if (b >= 0x80 && b <= 0x8f) return OPIZ;            // 带 4 字节位移的条件跳转
  if (b >= 0x70 && b <= 0x73) return OPM | OPI1;      // 打包数据的移位
  if (b == 0xa4 || b == 0xac || b == 0xba) return OPM | OPI1;   // shld、shrd、位测试组
  if (b >= 0xc2 && b <= 0xc6) return OPM | OPI1;      // 比较、插入与提取，都带一个选择字节
  if (b == 0x0f) return OPNO;                         // 3DNow! 的编码，本解码器不认
  if (b == 0x05 || b == 0x06 || b == 0x07 || b == 0x0b) return 0;   // syscall、clts、ud2
  if (b >= 0x30 && b <= 0x37) return 0;               // 读写机器专用寄存器、读计数器
  if (b >= 0xa0 && b <= 0xa2) return 0;               // 段寄存器压栈弹栈、cpuid
  if (b == 0xa8 || b == 0xa9) return 0;
  if (b >= 0xc8 && b <= 0xcf) return 0;               // bswap，寄存器编号在操作码里
  return OPM;
}

int ilen(const uint8_t *p, int n, Inst *o);  // 解出一条指令的长度，解不出时返回 0
void summary(void);                          // 各步各自汇报自己统计的东西
extern int mode32;                           // 非零时按 32 位模式译码，只有第 4 步看它
extern int nbytes, ninst;                    // main.c 数出的总字节数与总指令条数
#endif
