/* 第 2 步：一个最小的协作式调度器，建在 sw.S 的那条切换指令序列之上。 */
#ifndef CO_H
#define CO_H
#define CO_MAX 8
#define CO_STK (64 * 1024)

typedef struct Co {
  void *sp;                                  /* 被挂起时的栈指针，也就是它的全部现场 */
  char *stack;
  int alive;
} Co;

void co_create(void (*entry)(void *), void *arg);   /* 造一条执行流，现场是伪造的 */
void co_yield(void);                                /* 让给环上的下一条活着的执行流 */
void co_exit(void);                                 /* 本条执行流结束，不再被调度 */
void co_run(void);                                  /* 由主执行流进入调度器，全部结束才返回 */
extern int co_cur, co_n;
extern long co_switches;
#endif
