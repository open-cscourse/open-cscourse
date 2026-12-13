// 第 5 步：内核自己的两级分配器。伙伴系统按 2 的幂管物理页，对象缓存按尺寸管小对象。
// 用法：./m5 buddy 读 /proc/buddyinfo；./m5 slab 读 /proc/slabinfo（要 CAP_SYS_ADMIN）；
//       ./m5 press [MiB] 要一片内存并碰过一遍，再看高阶空闲块少了多少。
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/mman.h>

enum { ORDERS = 16, ZONES = 8, PAGE = 4096 };

typedef struct { char name[16]; int node; long cnt[ORDERS]; int n; } Zone;

static int read_buddy(Zone *z) {                   // 每行一个内存域，第 i 列是第 i 阶的空闲块数
  FILE *f = fopen("/proc/buddyinfo", "r");
  char line[512];
  int nz = 0;
  if (!f) return 0;
  while (fgets(line, sizeof line, f) && nz < ZONES) {
    int node;
    char name[16];
    char *p = line;
    if (sscanf(line, "Node %d, zone %15s", &node, name) != 2) continue;
    p = strstr(line, name) + strlen(name);
    Zone *q = &z[nz++];
    q->node = node, q->n = 0;
    snprintf(q->name, sizeof q->name, "%s", name);
    for (char *tok = strtok(p, " \t\n"); tok && q->n < ORDERS; tok = strtok(NULL, " \t\n"))
      q->cnt[q->n++] = atol(tok);
  }
  fclose(f);
  return nz;
}

static long meminfo_kb(const char *key) {
  FILE *f = fopen("/proc/meminfo", "r");
  char line[256];
  long v = -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, key, strlen(key)) == 0) { sscanf(line + strlen(key), " %ld", &v); break; }
  fclose(f);
  return v;
}

static int cmd_buddy(void) {
  Zone z[ZONES];
  int nz = read_buddy(z);
  long grand = 0;
  int orders = 0;
  printf("%-8s %6s", "内存域", "阶数");
  for (int i = 0; i < 11; i++) printf(" %7d", i);
  printf("  %9s %8s\n", "空闲合计", "最大块");
  for (int i = 0; i < nz; i++) {
    long free_kb = 0, big = 0;
    for (int o = 0; o < z[i].n; o++) {
      free_kb += z[i].cnt[o] * ((long)PAGE << o) / 1024;
      if (z[i].cnt[o]) big = (long)PAGE << o;
    }
    grand += free_kb;
    orders = z[i].n;
    printf("%-8s %6d", z[i].name, z[i].n);
    for (int o = 0; o < 11 && o < z[i].n; o++) printf(" %7ld", z[i].cnt[o]);
    printf("  %8ldK %7ldK\n", free_kb, big / 1024);
  }
  // 每一阶的块各占多少空闲内存，以及有多大比例的空闲内存还连成 2 MiB 以上的整块。
  long per[ORDERS] = { 0 }, high = 0;
  for (int i = 0; i < nz; i++)
    for (int o = 0; o < z[i].n; o++) {
      per[o] += z[i].cnt[o] * ((long)PAGE << o) / 1024;
      if (o >= 9) high += z[i].cnt[o] * ((long)PAGE << o) / 1024;
    }
  printf("各阶的块合计占用：");
  for (int o = 0; o < orders; o++) printf(" %d阶%ldM", o, per[o] / 1024);
  printf("\n");
  long memfree = meminfo_kb("MemFree:");
  printf("orders=%d maxorder=%d buddy_free=%ldK memfree=%ldK diff=%.1f%% high_order=%.1f%%\n",
         orders, orders - 1, grand, memfree, 100.0 * (double)(memfree - grand) / (double)memfree,
         100.0 * (double)high / (double)grand);
  return 0;
}

static int cmd_press(long mib) {
  Zone a[ZONES], b[ZONES];
  int nz = read_buddy(a);
  long n = mib << 20;
  char *p = mmap(NULL, (size_t)n, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (p == MAP_FAILED) return 1;
  if (madvise(p, (size_t)n, MADV_HUGEPAGE)) return 1;
  for (long i = 0; i < n; i += 2 << 20) p[i] = 1;  // 每 2 MiB 碰一下，逼内核取整块
  read_buddy(b);
  long d9 = 0;
  for (int i = 0; i < nz; i++)
    for (int o = 9; o < a[i].n; o++) d9 += (a[i].cnt[o] - b[i].cnt[o]) << (o - 9);
  printf("要了 %ldMiB 并每 2 MiB 碰一下，九阶及以上的块净减 %ld 个（折成 2 MiB 计），"
         "占这片内存的 %.0f%%\n", mib, d9, 100.0 * (double)d9 / (double)(mib / 2));
  printf("press=%ldMiB drop2m=%ld\n", mib, d9);
  munmap(p, (size_t)n);
  return 0;
}

typedef struct { char name[48]; long active, total, objsize, perslab, pages; } Cache;

static int cmd_slab(void) {
  FILE *f = fopen("/proc/slabinfo", "r");
  if (!f) {
    printf("slabinfo: 打不开，这个文件只有 root 读得了（slabinfo(5) 的 NOTES）\n");
    printf("caches=0 bad=0\n");
    return 0;
  }
  char line[512];
  Cache c[1024];
  int n = 0;
  long bad = 0, total_kb = 0;
  while (fgets(line, sizeof line, f) && n < 1024) {
    Cache t;
    if (sscanf(line, "%47s %ld %ld %ld %ld %ld", t.name, &t.active, &t.total, &t.objsize,
               &t.perslab, &t.pages) != 6)
      continue;
    if (t.name[0] == '#' || t.objsize <= 0) continue;
    if (t.perslab * t.objsize > t.pages * PAGE) bad++;   // 一片里装不下这么多对象就说明读错了列
    total_kb += t.total * t.objsize / 1024;
    c[n++] = t;
  }
  fclose(f);
  for (int i = 0; i < n; i++)                      // 按占用内存排个序，只看前几名
    for (int j = i + 1; j < n; j++)
      if (c[j].total * c[j].objsize > c[i].total * c[i].objsize) { Cache t = c[i]; c[i] = c[j], c[j] = t; }
  printf("%-22s %9s %9s %8s %8s %7s %7s\n", "对象缓存", "在用对象", "已分配", "对象大小",
         "每片对象", "每片页", "片内余");
  for (int i = 0; i < n && i < 12; i++)
    printf("%-22s %9ld %9ld %7ldB %8ld %7ld %6ldB\n", c[i].name, c[i].active, c[i].total,
           c[i].objsize, c[i].perslab, c[i].pages, c[i].pages * PAGE - c[i].perslab * c[i].objsize);
  printf("其中按尺寸分档的通用缓存：");
  for (int i = 0; i < n; i++)
    if (strncmp(c[i].name, "kmalloc-", 8) == 0 && strstr(c[i].name, "cg") == NULL)
      printf(" %s(%ldB,%ld/片)", c[i].name, c[i].objsize, c[i].perslab);
  printf("\ncaches=%d bad=%ld slab_kb=%ld meminfo_slab_kb=%ld\n", n, bad, total_kb,
         meminfo_kb("Slab:"));
  return 0;
}

int main(int argc, char **argv) {
  const char *cmd = argc > 1 ? argv[1] : "buddy";
  if (strcmp(cmd, "buddy") == 0) return cmd_buddy();
  if (strcmp(cmd, "slab") == 0) return cmd_slab();
  if (strcmp(cmd, "press") == 0) return cmd_press(argc > 2 ? atol(argv[2]) : 512);
  return 1;
}
