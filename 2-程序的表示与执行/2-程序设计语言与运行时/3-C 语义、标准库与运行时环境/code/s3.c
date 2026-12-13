/* 第 3 步：错误处理。实测返回值与 errno 的配合、errno 每个线程各一份这件事，
   以及把错误码翻译成文字的两个函数。
   cc -std=c11 -O1 -o s3 s3.c -lpthread      ./s3 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <limits.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

/* 两个线程各让一个调用失败，失败的原因不同；失败之后先睡一会儿，等另一个线程也失败，
   再回头读自己的 errno。如果 errno 是一份全局变量，后失败的那次就会把先失败的盖掉。 */
struct job { const char *who, *path, *mode; };

static void *worker(void *arg) {
  struct job *j = arg;
  errno = 0;
  FILE *f = fopen(j->path, j->mode);
  struct timespec nap = { 0, 50 * 1000 * 1000 };
  nanosleep(&nap, NULL);
  static _Thread_local char line[160];
  snprintf(line, sizeof line, "线程 %s: 返回 %s errno=%d(%s) &errno=%p",
           j->who, f ? "非空" : "NULL", errno, strerror(errno), (void *)&errno);
  return line;
}

int main(void) {
  /* 一、返回值说“失败了”，errno 说“为什么失败” */
  errno = 0;
  FILE *f = fopen("/这个文件不存在", "r");
  printf("fopen=%s errno=%d name=%s\n", f ? "非空" : "NULL", errno, strerror(errno));

  /* 二、成功的调用不会把 errno 清零，所以只有确认失败之后读它才有意义 */
  errno = ENOENT;
  f = fopen("/dev/null", "r");             /* 这次一定成功 */
  printf("成功之后 errno 仍是 %d\n", errno);
  fclose(f);

  /* 三、无法用返回值区分出错的函数，调用前要自己把 errno 清零 */
  errno = 0;
  long v = strtol("99999999999999999999", NULL, 10);
  printf("strtol=%ld errno=%d erange=%d\n", v, errno, errno == ERANGE);
  printf("LONG_MAX=%ld\n", LONG_MAX);

  /* 四、errno 是每个线程一份的 */
  pthread_t t1, t2;
  void *r1, *r2;
  struct job j1 = { "甲", "/这个文件不存在", "r" };   /* 预期 ENOENT */
  struct job j2 = { "乙", "/", "w" };                /* 预期 EISDIR：目录不能写 */
  pthread_create(&t1, NULL, worker, &j1);
  pthread_create(&t2, NULL, worker, &j2);
  pthread_join(t1, &r1);
  pthread_join(t2, &r2);
  printf("%s\n%s\n主线程 &errno=%p\n", (char *)r1, (char *)r2, (void *)&errno);

  /* 五、终端上反复出现的那句话就是这么来的 */
  errno = ENOENT;
  perror("s3");
  return 0;
}
