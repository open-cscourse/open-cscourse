/* 第 8 步：把前面学到的东西反过来用。栈帧里既存着返回地址也存着上一层的帧指针，
   顺着这条链走一遍就得到了调用栈；再把地址翻译成函数名，这就是最小的一个调试器。 */
#include <stdio.h>
#include "rec.h"

/* 开了帧指针以后，每一层栈帧的开头都是这两个字：保存的旧帧指针和返回地址 */
struct frame {
  struct frame *prev;
  void *ret;
};

/* 一张最小的符号表。调试器做的事情就是把一个地址落在哪个符号的范围里找出来。 */
struct sym {
  const char *name;
  const void *addr;
};
static struct sym syms[4];

/* 在符号表里找地址不超过 pc 的那个最靠后的符号 */
static const char *symbolize(const void *pc) {
  const char *best = "?";
  const void *at = 0;
  for (unsigned i = 0; i < sizeof syms / sizeof syms[0]; i++)
    if (syms[i].addr <= pc && (at == 0 || syms[i].addr > at)) {
      at = syms[i].addr;
      best = syms[i].name;
    }
  return best;
}

/* 顺着帧指针链往上走，把每一层的返回地址收起来。帧指针不再像一个栈地址时停下。 */
static int walk(void **out, int max) {
  struct frame *f = __builtin_frame_address(0);
  int n = 0;
  while (n < max && f != 0 && (char *)f->prev > (char *)f &&
         (char *)f->prev - (char *)f < (1 << 20)) {
    out[n++] = f->ret;
    f = f->prev;
  }
  return n;
}

/* 不让编译器把下面三个函数内联掉，否则调用链上就没有它们了 */
__attribute__((noinline)) static void report(void) {
  void *pc[8];
  int n = walk(pc, 8);
  printf("backtrace n=%d:", n);
  for (int i = 0; i < n; i++) printf(" %s", symbolize(pc[i]));
  printf("\n");
}

__attribute__((noinline)) static int bcell(int v) {
  report();
  return cell(v);
}

__attribute__((noinline)) static int bdeep(int v, int n) {
  return n == 0 ? v : bcell(bdeep(v, n - 1));
}

int main(void) {
  syms[0] = (struct sym){"report", (const void *)report};
  syms[1] = (struct sym){"bcell", (const void *)bcell};
  syms[2] = (struct sym){"bdeep", (const void *)bdeep};
  syms[3] = (struct sym){"main", (const void *)main};
  int v = bdeep(x0[0], 3);
  printf("v=%d ref=%d\n", v, deep_down(x0[0], 3));
  return 0;
}
