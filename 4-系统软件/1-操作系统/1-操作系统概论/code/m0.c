/* 第 0 步：一个程序就是一台状态机。状态是栈帧的列表加上全局变量，
   迁移是执行最顶上那个栈帧的当前语句。把汉诺塔的递归版本按这个定义
   逐字翻译成显式的栈帧数组，两个版本的输出应当逐字相同。 */
#include <stdio.h>
#include <string.h>

enum { MAXD = 24 };

static long moves;                       /* 全局变量，是状态的一部分 */
static char log_rec[1 << 16], log_sm[1 << 16];
static char *out;                        /* 当前往哪份记录里写 */

static void move(int from, int to) {     /* 唯一一处对外界的影响 */
  moves++;
  if (out) out += sprintf(out, "%d->%d ", from, to);
}

static void hanoi(int n, int from, int to, int via) {
  if (n == 1) { move(from, to); return; }
  hanoi(n - 1, from, via, to);
  move(from, to);
  hanoi(n - 1, via, to, from);
}

typedef struct { int n, from, to, via, pc; } Frame;   /* 一个栈帧 */

static Frame stk[MAXD + 1];
static int top;

static void push(int n, int from, int to, int via) {
  stk[++top] = (Frame){ n, from, to, via, 0 };
}

/* 状态机版本：每一轮只执行栈顶那个栈帧的一条语句，然后更新它的 pc。 */
static void hanoi_sm(int n, int from, int to, int via, int trace) {
  top = -1;
  push(n, from, to, via);
  while (top >= 0) {
    Frame *f = &stk[top];
    if (trace && top <= 2)
      printf("    栈深 %d 栈顶 (n=%d, %d->%d, pc=%d) moves=%ld\n",
             top + 1, f->n, f->from, f->to, f->pc, moves);
    if (f->n == 1) { move(f->from, f->to); top--; continue; }
    switch (f->pc++) {
      case 0: push(f->n - 1, f->from, f->via, f->to); break;
      case 1: move(f->from, f->to); break;
      case 2: push(f->n - 1, f->via, f->to, f->from); break;
      default: top--;
    }
  }
}

int main(void) {
  out = log_rec; moves = 0;
  hanoi(3, 1, 3, 2);
  long m_rec = moves;

  out = log_sm; moves = 0;
  printf("状态机版本前几步的状态：\n");
  hanoi_sm(3, 1, 3, 2, 1);
  long m_sm = moves;

  printf("递归 %ld 步：%s\n", m_rec, log_rec);
  printf("状态机 %ld 步：%s\n", m_sm, log_sm);
  printf("两份记录相同=%d\n", strcmp(log_rec, log_sm) == 0);

  out = NULL; moves = 0; hanoi(20, 1, 3, 2); m_rec = moves;
  out = NULL; moves = 0; hanoi_sm(20, 1, 3, 2, 0); m_sm = moves;
  printf("20 层：递归 %ld 步，状态机 %ld 步，栈帧最深 %d 层\n", m_rec, m_sm, 20);
  return 0;
}
