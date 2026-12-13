/* 映射那个大共享库，把它读一遍，等别的进程也就绪之后报出自己的驻留集与比例集。
   Rss 是这个进程映射到的物理页，Pss 把每一页按共享它的进程数分摊。 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

extern int touch(void);

int main(void) {
  touch();
  sleep(2);                                  /* 等四个进程都起来，这样分摊才算得准 */
  char line[512];
  unsigned long lo, hi;
  int in = 0;
  long rss = 0, pss = 0;
  FILE *f = fopen("/proc/self/smaps", "r");
  while (fgets(line, sizeof line, f)) {
    if (sscanf(line, "%lx-%lx ", &lo, &hi) == 2)     /* 一条映射的开头 */
      in = strstr(line, "libblob.so") != NULL;
    else if (in && strncmp(line, "Rss:", 4) == 0) rss += atol(line + 4);
    else if (in && strncmp(line, "Pss:", 4) == 0) pss += atol(line + 4);
  }
  fclose(f);
  printf("Rss=%ld Pss=%ld\n", rss, pss);
  fflush(stdout);
  sleep(2);                                  /* 自己先别退出，免得影响别人的分摊 */
  return 0;
}
