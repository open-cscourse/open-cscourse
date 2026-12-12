/* 第 3 步用来检验调用约定的几个类型与函数。abi.S 是手写的汇编，它按 System V AMD64
   ABI 的规定放参数、取返回值；C 这一侧只按 C 的写法调用和被调用。两边都对得上，
   说明那份约定确实是双方共同遵守的同一份。 */
#ifndef ABI_H
#define ABI_H

/* 8 字节，整数类，按规范在 %rax 里返回 */
struct pair { int a, b; };
/* 16 字节，两个整数类的八字节，按规范在 %rax 与 %rdx 里返回 */
struct quad { int a, b, c, d; };
/* 24 字节，超过两个八字节，按规范走内存，调用者把存放空间的地址放进 %rdi */
struct big { int v[6]; };

extern int nine_out[9];     // nine 把收到的九个参数抄到这里
void nine(int a1, int a2, int a3, int a4, int a5, int a6, int a7, int a8, int a9);

/* 下面四个由手写汇编定义，由 C 调用 */
void call_nine(void);
struct pair ret_pair(void);
struct quad ret_quad(void);
struct big ret_big(void);

#endif
