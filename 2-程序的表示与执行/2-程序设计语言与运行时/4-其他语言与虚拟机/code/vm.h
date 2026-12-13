// 本小节那台栈式虚拟机各步共用的定义：内存段编号、操作码和指令格式。
// vm0.c 到 vm3.c 是同一台机器的四个版本，每一步只加几条指令。
#ifndef VM_H
#define VM_H
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

// 整台机器的内存只有这么多个字，字数取成 2 的幂，访存一律先与掩码相与。
enum { RAM_WORDS = 1 << 16, RAM_MASK = RAM_WORDS - 1 };
// 0 号单元是栈指针，1 到 3 号单元是三个浮动段的基址，静态区从 16 号单元开始。
enum { R_SP = 0, R_LCL = 1, R_ARG = 2, R_THIS = 3, STATIC_BASE = 16, STACK_BASE = 256 };

// 内存段。编译器把每个变量映射到某个段的某个下标，虚拟机实现再把段映射到真实
// 地址，两边只通过这套编号打交道，所以同一份字节码换一台机器不必重译。
enum { S_CONST, S_LOCAL, S_ARG, S_STATIC, S_THIS, S_POINTER };

enum {
  // 第 0 步：十二条指令就够算任意算术逻辑表达式
  OP_PUSH, OP_POP, OP_ADD, OP_SUB, OP_NEG,
  OP_EQ, OP_LT, OP_GT, OP_AND, OP_OR, OP_NOT, OP_HALT,
  // 第 1 步：控制流与函数调用
  OP_LABEL, OP_GOTO, OP_IFGOTO, OP_FUNC, OP_CALL, OP_RET,
  // 第 2 步：对象
  OP_NEW, OP_CALLV
};

// 一条指令占三个字段：操作码、段编号（或方法表槽号）、下标（或常量、标号、参数个数）。
struct ins { uint8_t op; int16_t seg; int32_t i; };

#define PUSH(s, k) { OP_PUSH, (s), (k) }
#define POP(s, k) { OP_POP, (s), (k) }
#define OP(o) { (o), 0, 0 }

#endif
