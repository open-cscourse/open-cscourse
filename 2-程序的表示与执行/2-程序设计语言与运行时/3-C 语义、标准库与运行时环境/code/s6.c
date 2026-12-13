/* 第 6 步：运行时环境交给程序的东西。实测命令行参数与环境变量放在哪里、是谁交过来的，
   以及退出状态怎么被外面看见。
   cc -std=c11 -O1 -o s6 s6.c      ./s6 一个参数 */
#define _POSIX_C_SOURCE 200809L
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;          /* libc 定义的全局变量，由启动代码赋值 */

/* getenv 做的事情不过是在 environ 这个以空指针结尾的字符串数组里找一项 "名字=值"。 */
static char *my_getenv(const char *name) {
  size_t n = strlen(name);
  for (char **p = environ; *p; p++)
    if (strncmp(*p, name, n) == 0 && (*p)[n] == '=') return *p + n + 1;
  return NULL;
}

/* 子进程只做一件事：以给定的状态码结束，让父进程看看外面收到的是什么。 */
static int child_status(int code, int use_exit) {
  fflush(NULL);
  pid_t pid = fork();
  if (pid == 0) {
    if (use_exit) exit(code);
    _exit(code);
  }
  int st = 0;
  waitpid(pid, &st, 0);
  return WIFEXITED(st) ? WEXITSTATUS(st) : -1;
}

int main(int argc, char **argv, char **envp) {
  int nenv = 0;
  while (envp[nenv]) nenv++;
  printf("argc=%d argv0=%s argv_end=%s envp==environ=%d nenv=%d\n",
         argc, argv[0], argv[argc] == NULL ? "NULL" : "非空",
         envp == environ, nenv);
  /* 两个数组在初始栈上紧挨着：argv 的 argc+1 项之后就是 envp 的第一项 */
  printf("argv=%p envp=%p 相差=%td 项\n", (void *)argv, (void *)envp,
         (ptrdiff_t)(envp - argv));
  /* 字符串本身放在更高的地址上，与数组相隔一段 */
  printf("argv0字符串-argv数组=%td 字节 PATH前10字节=%.10s\n",
         (char *)argv[0] - (char *)argv, getenv("PATH"));
  printf("自己遍历environ找到的PATH与getenv一致=%d\n",
         strcmp(getenv("PATH"), my_getenv("PATH")) == 0);
  /* 退出状态只有低 8 位能出去 */
  printf("exit(0)=%d exit(2)=%d exit(300)=%d exit(-1)=%d\n",
         child_status(0, 1), child_status(2, 1), child_status(300, 1),
         child_status(-1, 1));
  printf("EXIT_SUCCESS=%d EXIT_FAILURE=%d\n", EXIT_SUCCESS, EXIT_FAILURE);
  return 0;
}
