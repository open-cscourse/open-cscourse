/* 量一量这个进程的地址空间：在代码、只读数据、已初始化数据、未初始化数据、堆、栈和
   匿名映射区各放一样东西，再从 /proc/self/maps 找出每个地址落在哪一段映射里。 */
#define _DEFAULT_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <inttypes.h>
#include <string.h>
#include <unistd.h>
#include <sys/mman.h>

int initialized = 1;                 /* 有初值的全局变量落在 .data */
int zeroed[4096];                    /* 无初值的全局变量落在 .bss，目标文件里不占空间 */
const char *literal = "hi";          /* 指针在 .data，字面量 "hi" 在 .rodata */

#define NMAP 512
static struct { uintptr_t lo, hi; char perm[8], path[160]; } map[NMAP];
static int nmap;

static void read_maps(void) {
  FILE *f = fopen("/proc/self/maps", "r");
  char line[512];
  nmap = 0;
  while (f != NULL && nmap < NMAP && fgets(line, sizeof line, f)) {
    map[nmap].path[0] = '\0';
    if (sscanf(line, "%" SCNxPTR "-%" SCNxPTR " %7s %*s %*s %*s %159s",
               &map[nmap].lo, &map[nmap].hi, map[nmap].perm, map[nmap].path) >= 3)
      nmap++;
  }
  if (f != NULL) fclose(f);
}

/* 打印一个地址，以及包含它的那段映射的区间、权限和来源。 */
static void show(const char *what, const void *p) {
  uintptr_t a = (uintptr_t)p;
  const char *base;
  for (int i = 0; i < nmap; i++)
    if (a >= map[i].lo && a < map[i].hi) {
      base = strrchr(map[i].path, '/');
      printf("%-10s %14p  %12zx %s %s\n", what, p, map[i].hi - map[i].lo,
             map[i].perm, base ? base + 1 : (map[i].path[0] ? map[i].path : "匿名"));
      return;
    }
  printf("%-10s %14p  不在任何映射里\n", what, p);
}

int main(void) {
  static int once;                   /* 静态局部变量也在 .bss，全程只有一份 */
  int local;                         /* 自动变量在本层的栈帧里 */
  void *small = malloc(64);          /* 小请求由 brk 扩出来的堆满足 */
  void *big = malloc(4 * 1024 * 1024);           /* 大请求 glibc 直接走 mmap */
  void *anon = mmap(NULL, 4096, PROT_READ | PROT_WRITE,
                    MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  once = 1;
  read_maps();
  show("代码", (void *)(uintptr_t)main);
  show("只读数据", literal);
  show("已初始化", &initialized);
  show("未初始化", zeroed);
  show("静态局部", &once);
  show("堆", small);
  show("大块 mmap", big);
  show("匿名映射", anon);
  show("栈", &local);
  /* 这些关系在 Linux x86-64 上恒成立，测试脚本按它们检查。 */
  printf("order %d %d %d %d %d %d\n",
         (void *)(uintptr_t)main < (void *)literal,
         (void *)literal < (void *)&initialized,
         (void *)&initialized < (void *)zeroed,
         (void *)zeroed < small,
         small < big,
         big < (void *)&local);
  printf("brk_bytes %td mmap_gap_gib %td\n",
         (char *)sbrk(0) - (char *)small, ((char *)big - (char *)small) >> 30);
  free(small); free(big); munmap(anon, 4096);
  return 0;
}
