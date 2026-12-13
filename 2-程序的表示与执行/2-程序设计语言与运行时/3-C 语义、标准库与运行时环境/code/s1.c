/* 第 1 步：把 C 运行时加回来。实测从入口到 main 的那条调用路径，main 之前和之后
   各自执行了什么，以及 exit 与 _exit 在缓冲区上的差别。
   cc -std=c11 -O1 -rdynamic -o s1 s1.c      ./s1 [exit|_exit] */
#define _GNU_SOURCE
#include <execinfo.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

static void say(const char *s) { printf("%s ", s); }

/* 构造函数属性让一个函数在 main 之前运行，括号里的数字越小越早；
   析构函数属性让它在 exit 的清理阶段运行。两者都是 GCC 扩展，不在 C 标准里。 */
__attribute__((constructor(101))) static void early(void) { say("ctor-101"); }
__attribute__((constructor))      static void ctor(void)  { say("ctor-默认"); }
__attribute__((destructor))       static void dtor(void)  { say("dtor"); }

static void bye1(void) { say("atexit-先注册"); }
static void bye2(void) { say("atexit-后注册"); }

/* 从 main 往回走一遍调用栈，看看是谁把我们叫起来的。 */
static void who_called_main(void) {
  void *frame[8];
  int n = backtrace(frame, 8);
  char **name = backtrace_symbols(frame, n);
  printf("\n调用栈 %d 层：", n);
  for (int i = 0; i < n; i++) printf("%s  ", name[i]);
  printf("\n");
  free(name);
}

int main(int argc, char **argv) {
  say("main");
  atexit(bye1);
  atexit(bye2);
  who_called_main();
  /* 子进程往全缓冲的标准输出里写一行不带换行的字，然后按指定的方式结束。 */
  if (argc > 1) {
    fflush(NULL);
    if (fork() == 0) {
      printf("[这一行还在缓冲区里]");
      if (strcmp(argv[1], "exit") == 0) exit(0);   /* 冲刷缓冲区再退出 */
      _exit(0);                                    /* 直接结束，缓冲区里的内容丢掉 */
    }
    wait(NULL);
    printf("子进程用 %s 结束 ", argv[1]);
  }
  return 0;
}
