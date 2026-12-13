#include "co.h"
#include <stdlib.h>

void sw(void **save_sp, void **load_sp);     /* 在 sw.S 里 */
void sw_start(void);

static Co co[CO_MAX];
static Co host;                              /* 主执行流 */
int co_cur = -1, co_n;
long co_switches;

void co_create(void (*entry)(void *), void *arg) {
  Co *c = &co[co_n++];
  c->stack = aligned_alloc(16, CO_STK);
  void **sp = (void **)(c->stack + CO_STK);  /* 栈从高地址往低地址长 */
  *--sp = (void *)sw_start;                  /* ret 取走它，跳到那段接参数的跳板 */
  *--sp = 0;                                 /* %rbp */
  *--sp = 0;                                 /* %rbx */
  *--sp = arg;                               /* %r12：跳板把它送进第一个参数寄存器 */
  *--sp = (void *)entry;                     /* %r13：跳板跳到它 */
  *--sp = 0;                                 /* %r14 */
  *--sp = 0;                                 /* %r15 */
  c->sp = sp;
  c->alive = 1;
}

/* 轮转：从当前这条往后找第一条还活着的，把处理器让给它 */
static int co_next(void) {
  for (int i = 1; i <= co_n; i++)
    if (co[(co_cur + i) % co_n].alive) return (co_cur + i) % co_n;
  return -1;
}

void co_yield(void) {
  int prev = co_cur, next = co_next();
  if (next < 0 || next == prev) return;      /* 没有别人可让，只好自己接着跑 */
  co_cur = next;
  co_switches++;
  sw(&co[prev].sp, &co[next].sp);
}

void co_exit(void) {
  int prev = co_cur, next = co_next();
  co[prev].alive = 0;
  co_switches++;
  if (next < 0 || next == prev) sw(&co[prev].sp, &host.sp);   /* 最后一条，回到主执行流 */
  else { co_cur = next; sw(&co[prev].sp, &co[next].sp); }
}

void co_run(void) {
  co_cur = 0;
  sw(&host.sp, &co[0].sp);
  for (int i = 0; i < co_n; i++) free(co[i].stack);
  co_n = 0;
  co_cur = -1;
}
