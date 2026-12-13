/* 数系统调用的办法：把标准输出换成一个 SOCK_SEQPACKET 类型的套接字。这种套接字保留
   报文边界，一次 write 在读端就是一条报文，于是数报文就等于数系统调用，既不需要调试器
   也不需要特权。body 在子进程里跑，以免它改动的缓冲设置影响后面几次测量。 */
#define _POSIX_C_SOURCE 200809L
#include "cnt.h"
#include <stdlib.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

int count_writes(void (*body)(void), long *bytes) {
  int sv[2];
  if (socketpair(AF_UNIX, SOCK_SEQPACKET, 0, sv) < 0) exit(2);
  fflush(NULL);                       /* fork 之前先冲刷，否则子进程会把父进程的残留再写一遍 */
  pid_t pid = fork();
  if (pid < 0) exit(2);
  if (pid == 0) {
    close(sv[0]);
    dup2(sv[1], 1);                   /* 子进程的标准输出接到套接字上 */
    close(sv[1]);
    body();
    exit(0);                          /* 退出时冲刷缓冲区，最后一次 write 也数得到 */
  }
  close(sv[1]);
  int n = 0;
  long tot = 0;
  char buf[65536];
  for (;;) {
    ssize_t r = read(sv[0], buf, sizeof buf);
    if (r <= 0) break;
    n++;                              /* 收到一条报文，就是子进程发出过一次 write */
    tot += r;
  }
  close(sv[0]);
  int st;
  waitpid(pid, &st, 0);
  if (bytes) *bytes = tot;
  return n;
}
