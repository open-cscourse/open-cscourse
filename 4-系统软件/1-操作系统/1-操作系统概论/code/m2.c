/* 第 2 步：隔离。同一个虚拟地址在两个互不相干的进程里存着不同的值；
   越界访问、特权指令和访问物理内存都被挡住。
   用法：m2            跑全部四项实验
         m2 hold 值    由 m2 自己启动的子进程使用 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/wait.h>

int global = 0;        /* 编译时加 -no-pie，它的地址在链接时就定死了 */

static void try_open(const char *path) {
  int fd = open(path, O_RDONLY);
  printf("打开 %-12s 返回 %d errno=%d(%s)\n", path, fd,
         fd < 0 ? errno : 0, fd < 0 ? strerror(errno) : "成功");
  if (fd >= 0) close(fd);
}

int main(int argc, char **argv) {
  if (argc == 3 && strcmp(argv[1], "hold") == 0) {
    global = atoi(argv[2]);                  /* 两个进程各写各的 */
    printf("  进程 %d：&global=%p global=%d\n", getpid(), (void *)&global, global);
    fflush(NULL);
    sleep(1);                                /* 等另一个进程也写完，再回头看自己的 */
    printf("  进程 %d：一秒之后 global 仍然是 %d\n", getpid(), global);
    fflush(NULL);
    return 0;
  }

  printf("同一个地址，两个进程：\n");
  fflush(NULL);
  for (int i = 0; i < 2; i++)
    if (fork() == 0) {
      char v[8];
      snprintf(v, sizeof v, "%d", i + 1);
      execl(argv[0], argv[0], "hold", v, (char *)NULL);
      _exit(127);
    }
  while (wait(NULL) > 0) continue;

  int st;
  if (fork() == 0) { *(char *)0x1000 = 1; _exit(0); }   /* 写一个没有映射的地址 */
  wait(&st);
  printf("写 0x1000：被信号终止=%d 信号=%d shell 看到的退出状态=%d\n",
         WIFSIGNALED(st) != 0, WIFSIGNALED(st) ? WTERMSIG(st) : 0,
         WIFSIGNALED(st) ? 128 + WTERMSIG(st) : WEXITSTATUS(st));

  if (fork() == 0) { __asm__ volatile("cli"); _exit(0); }  /* 关中断，特权指令 */
  wait(&st);
  printf("执行 cli：被信号终止=%d 信号=%d\n",
         WIFSIGNALED(st) != 0, WIFSIGNALED(st) ? WTERMSIG(st) : 0);

  try_open("/dev/mem");      /* 物理内存 */
  try_open("/proc/1/mem");   /* 别人的地址空间 */
  try_open("/proc/self/mem");/* 自己的地址空间 */
  return 0;
}
