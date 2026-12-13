// 第 1 步：分段。每个程序按代码、只读数据、可写数据、栈分成四段，每段一个基址与界限。
// 用法：./m1 t 做一遍地址翻译、越界与权限检查、重定位与共享的实验；
//       ./m1 o|s|p 在第 0 步那条任务流上分别按整块、按段、按定长页装入，比较碎片。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { MEM = 1 << 20, TICKS = 2000, PAGE = 4096, MAXJOB = 4096, MAXHOLE = 1 << 16 };
enum { NSEG = 4, R = 4, W = 2, X = 1 };            // 段的三种权限位

typedef struct { long base, limit; int perm; const char *name; } Seg;

// 分段的地址翻译：逻辑地址的高四位选段，低位是段内偏移。偏移不小于界限就是越界，
// 本次访问要的权限不在段的权限里就是越权，两者都由硬件在翻译的时候查出来。
static long translate(const Seg *tab, unsigned long laddr, int want, const char **err) {
  int s = (int)(laddr >> 28);
  long off = (long)(laddr & 0x0fffffff);
  *err = NULL;
  if (s >= NSEG) { *err = "段号越界"; return -1; }
  if (off >= tab[s].limit) { *err = "段内偏移越界"; return -1; }
  if ((tab[s].perm & want) != want) { *err = "权限不足"; return -1; }
  return tab[s].base + off;
}

static int trans_test(void) {
  Seg a[NSEG] = { { 0x10000, 0x2400, R | X, "代码" }, { 0x12400, 0x0800, R, "只读数据" },
                  { 0x12c00, 0x1000, R | W, "可写数据" }, { 0x20000, 0x4000, R | W, "栈" } };
  Seg b[NSEG];
  memcpy(b, a, sizeof b);
  for (int s = 0; s < NSEG; s++) b[s].base += 0x40000;          // 整个程序搬家 256 KiB
  b[0].base = a[0].base;                                        // 代码段两个进程共用一份

  struct { unsigned long laddr; int want; const char *what; } t[] = {
    { 0x00000120, R | X, "取一条指令" },      { 0x10000040, R, "读一个常量字符串" },
    { 0x20000008, R | W, "写一个全局变量" },  { 0x30003ff8, R | W, "压一个栈帧" },
    { 0x10000010, R | W, "写只读数据段" },    { 0x00002400, R | X, "取代码段末尾之后的指令" },
    { 0x30004000, R | W, "栈再往下伸一页" },
  };
  int faults = 0;
  for (size_t i = 0; i < sizeof t / sizeof t[0]; i++) {
    const char *e1, *e2;
    long pa = translate(a, t[i].laddr, t[i].want, &e1);
    long pb = translate(b, t[i].laddr, t[i].want, &e2);
    printf("  %s：逻辑 %#010lx -> ", t[i].what, t[i].laddr);
    if (pa < 0) { printf("故障（%s）\n", e1); faults++; continue; }
    printf("进程甲 %#07lx，进程乙 %#07lx%s\n", (unsigned long)pa, (unsigned long)pb,
           pa == pb ? "（同一份物理内存）" : "");
  }
  // 重定位：进程乙的三个私有段整体挪了 0x40000，同一个逻辑地址因此落在挪过之后的位置上，
  // 程序里的地址一个字节也不必改；代码段的基址相同，两个进程指向同一份物理代码。
  int ok = 1;
  for (unsigned long off = 0; off < 0x800; off += 0x100) {
    const char *e;
    long pa = translate(a, 0x20000000 | off, R | W, &e);
    long pb = translate(b, 0x20000000 | off, R | W, &e);
    if (pb - pa != 0x40000) ok = 0;
  }
  printf("faults=%d relocated=%s shared_text=%s\n", faults, ok ? "yes" : "no",
         a[0].base == b[0].base ? "yes" : "no");
  return 0;
}

// 下面是装入实验。空闲区间表与第 0 步相同，只是装入的单位从整块变成段或页。
typedef struct { long start, size; } Hole;
static Hole hole[MAXHOLE];
static int nhole;
typedef struct { long start[272], part[272]; int n; long size; int end; int live; } Job;
static Job job[MAXJOB];
static int njob;

static unsigned long long seed = 20260408;
static unsigned rnd(unsigned n) {
  seed = seed * 6364136223846793005ULL + 1442695040888963407ULL;
  return (unsigned)((seed >> 33) % n);
}

static void release(long start, long size) {
  int i = 0;
  while (i < nhole && hole[i].start < start) i++;
  memmove(&hole[i + 1], &hole[i], (size_t)(nhole - i) * sizeof(Hole));
  hole[i] = (Hole){ start, size };
  nhole++;
  if (i + 1 < nhole && hole[i].start + hole[i].size == hole[i + 1].start) {
    hole[i].size += hole[i + 1].size;
    memmove(&hole[i + 1], &hole[i + 2], (size_t)(nhole - i - 2) * sizeof(Hole));
    nhole--;
  }
  if (i > 0 && hole[i - 1].start + hole[i - 1].size == hole[i].start) {
    hole[i - 1].size += hole[i].size;
    memmove(&hole[i], &hole[i + 1], (size_t)(nhole - i - 1) * sizeof(Hole));
    nhole--;
  }
}

static long take_first(long size) {                // 首次适配，装不下返回 -1
  for (int i = 0; i < nhole; i++) {
    if (hole[i].size < size) continue;
    long at = hole[i].start;
    hole[i].start += size, hole[i].size -= size;
    if (hole[i].size == 0) {
      memmove(&hole[i], &hole[i + 1], (size_t)(nhole - i - 1) * sizeof(Hole));
      nhole--;
    }
    return at;
  }
  return -1;
}

// 把一个任务切成若干块：整块模式一块，分段模式按四段的固定比例切，分页模式按 4 KiB 切。
static int split(long total, char mode, long *part) {
  if (mode == 'o') { part[0] = total; return 1; }
  if (mode == 's') {
    part[0] = (total * 2 / 5) & ~63L;              // 代码段
    part[1] = (total / 10) & ~63L;                 // 只读数据段
    part[2] = (total / 5) & ~63L;                  // 可写数据段
    part[3] = total - part[0] - part[1] - part[2]; // 栈
    return NSEG;
  }
  int n = (int)((total + PAGE - 1) / PAGE);
  for (int i = 0; i < n; i++) part[i] = PAGE;
  return n;
}

static int fit_test(char mode) {
  long pending = 0, part[272];
  int pend_dur = 0, npart = 0;
  long placed = 0, blocked = 0, sum_used = 0, sum_holes = 0;
  long internal = 0, requested = 0, occupied = 0, starve = 0;

  hole[nhole++] = (Hole){ 0, MEM };
  for (int t = 0; t < TICKS; t++) {
    for (int k = 0; k < njob; k++)                 // 释放到期任务的每一块
      if (job[k].live && job[k].end == t) {
        job[k].live = 0;
        for (int i = 0; i < job[k].n; i++) release(job[k].start[i], job[k].part[i]);
      }

    for (;;) {
      if (pending == 0) {                          // 任务流与第 0 步逐个相同
        pending = 8192 + 1024 * (long)rnd(185);
        pend_dur = 1 + (int)rnd(40);
        npart = split(pending, mode, part);
      }
      long need = 0;
      for (int i = 0; i < npart; i++) need += part[i];
      long free_total = 0;
      for (int h = 0; h < nhole; h++) free_total += hole[h].size;
      if (free_total < need) { blocked++; break; }

      Job j = { { 0 }, { 0 }, npart, pending, t + pend_dur, 1 };
      int done = 0;
      for (; done < npart; done++) {                // 逐块装入，任何一块装不下就整个回退
        long at = take_first(part[done]);
        if (at < 0) break;
        j.start[done] = at, j.part[done] = part[done];
      }
      if (done < npart) {                           // 总空闲够却装不进去，这就是外部碎片
        for (int i = 0; i < done; i++) release(j.start[i], j.part[i]);
        blocked++, starve++;
        break;
      }
      if (njob == MAXJOB) break;
      job[njob++] = j;
      placed++;
      internal += need - pending;                  // 定长页向上取整多出来的那些字节
      requested += pending;
      pending = 0;
    }

    long used = 0;
    for (int k = 0; k < njob; k++)
      if (job[k].live)
        for (int i = 0; i < job[k].n; i++) used += job[k].part[i];
    sum_used += used, sum_holes += nhole;
    if (used > occupied) occupied = used;
  }
  printf("mode=%c placed=%ld blocked=%ld starve=%ld holes=%.2f util=%.3f internal=%.3f peak=%.3f\n",
         mode, placed, blocked, starve, (double)sum_holes / TICKS,
         (double)sum_used / ((double)MEM * TICKS),
         (double)internal / (double)(requested ? requested : 1), (double)occupied / MEM);
  return 0;
}

int main(int argc, char **argv) {
  char mode = argc > 1 ? argv[1][0] : 't';
  if (mode == 't') return trans_test();
  return fit_test(mode);
}
