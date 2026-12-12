/* 单步计数器。x86-64 的 EFLAGS 里有一位 TF，置上它以后处理器每执行完一条指令就产生
   一次调试异常，Linux 把它交给本进程的 SIGTRAP 处理函数。异常在一条指令执行完之后
   报出来，此时 RIP 已经指向下一条指令，所以处理函数每次看见的地址正是即将执行的那条
   指令的地址，把这些地址记下来就得到了逐条指令的执行次数。 */
#define _GNU_SOURCE
#include "trace.h"
#include <signal.h>
#include <string.h>
#include <ucontext.h>

#define TF 0x100   // EFLAGS 第 8 位，单步标志
#define SPAN 2048  // 统计区间最长这么多字节

static const unsigned char *base;    // 统计区间的起点
static long span;                    // 统计区间的长度
static long count;                   // 区间内一共执行了多少条指令
static long hist[SPAN];              // 区间内每个字节偏移上执行了多少次
static volatile int armed;           // 是否还要继续单步

static void on_trap(int sig, siginfo_t *si, void *ctx) {
  (void)sig;
  (void)si;
  ucontext_t *uc = ctx;
  const unsigned char *rip = (const unsigned char *)uc->uc_mcontext.gregs[REG_RIP];
  long off = rip - base;
  if (off >= 0 && off < span) {
    count++;
    hist[off]++;
  }
  /* 处理函数自己不会被单步，因为处理器进入它之前已经把当前的 TF 清掉了；但信号上下文
     里保存的那一份仍然置着，返回时会被恢复。所以要停下单步，得在上下文里把它清掉。 */
  if (armed)
    uc->uc_mcontext.gregs[REG_EFL] |= TF;
  else
    uc->uc_mcontext.gregs[REG_EFL] &= ~(long)TF;
}

void trace_begin(const void *fn, long n) {
  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_sigaction = on_trap;
  sa.sa_flags = SA_SIGINFO;
  sigaction(SIGTRAP, &sa, 0);
  base = fn;
  span = n < SPAN ? n : SPAN;
  count = 0;
  memset(hist, 0, sizeof hist);
  armed = 1;
  __asm__ volatile("pushf\n\torl $0x100,(%%rsp)\n\tpopf" ::: "cc");
}

long trace_end(void) {
  armed = 0;   // 下一次陷入时处理函数会把上下文里的 TF 清掉，单步就此停下
  return count;
}

long trace_at(long off) { return off >= 0 && off < span ? hist[off] : -1; }
