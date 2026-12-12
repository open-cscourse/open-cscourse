/* 第 4 步：寄存器保存是一份双向的合同。两个手写的激活函数算的是同一个 ReLU，
   一个把借用的寄存器还回去，一个不还，看调用者会怎样。 */
#include <stdio.h>
#include <sys/wait.h>
#include <unistd.h>
#include "nn.h"
#include "save.h"
#include "trace.h"

int main(void) {
  /* 从调用者这一侧看：%rbx 里的记号过了一次调用还在不在 */
  printf("mark=%#lx polite=%#lx rude=%#lx\n",
         0x1234567812345678L, probe_rbx(act_polite), probe_rbx(act_rude));

  int ref[HID], got[HID];
  layer1(w1, b1, x0, ref);
  layer1_act(w1, b1, x0, got, act_polite);
  int same = 1;
  for (int i = 0; i < HID; i++) same = same && ref[i] == got[i];
  printf("polite_same=%d h=%d,%d,%d,%d\n", same, got[0], got[1], got[2], got[3]);

  /* 守约定的那一版多出来的指令就是那五对 push 与 pop。两个数要各自马上打印出来：
     把前一个数留到调用 act_rude 之后再打印，编译器会把它放进 %rbx，于是它也被清掉。 */
  trace_begin((const void *)act_polite, 128);
  int vp = act_polite(-300);
  printf("act_polite insns=%ld relu=%d\n", trace_end(), vp);
  trace_begin((const void *)act_rude, 128);
  int vr = act_rude(-300);
  printf("act_rude insns=%ld relu=%d\n", trace_end(), vr);

  /* layer1_act 把六个要活过调用的值全放在被调用者保存寄存器里，其中有三个是指针。
     不守约定的那一版会把它们一起清掉，所以交给一个子进程去跑，看它怎么死的。 */
  fflush(stdout);
  pid_t pid = fork();
  if (pid == 0) {
    layer1_act(w1, b1, x0, got, act_rude);
    _exit(0);
  }
  int st = 0;
  waitpid(pid, &st, 0);
  printf("rude_child signaled=%d signal=%d\n", WIFSIGNALED(st), WTERMSIG(st));
  return 0;
}
