// 第 4 步：内核自己那一半地址空间。用户态能观察到的只有分界线在哪里、越过去会怎样，
// 以及（有权限时）内核代码落在高端的哪个位置；更里面的布局按内核文档说。
// 用法：./m4
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <setjmp.h>
#include <signal.h>
#include <errno.h>
#include <sys/mman.h>

static sigjmp_buf jb;
static volatile sig_atomic_t code;
static volatile unsigned long fault_at;

static void on_fault(int sig, siginfo_t *si, void *ctx) {
  (void)sig, (void)ctx;
  code = si->si_code;
  fault_at = (unsigned long)si->si_addr;
  siglongjmp(jb, 1);
}

// 读一个地址，读得动就返回 0，挨了段错误就返回信号里的 si_code。
static int try_read(unsigned long a) {
  struct sigaction sa = { 0 }, old;
  sa.sa_sigaction = on_fault;
  sa.sa_flags = SA_SIGINFO;
  sigaction(SIGSEGV, &sa, &old);
  code = 0, fault_at = 0;
  int r = 0;
  if (sigsetjmp(jb, 1) == 0) {
    volatile unsigned char v = *(volatile unsigned char *)a;
    (void)v;
  } else {
    r = (int)code;
  }
  sigaction(SIGSEGV, &old, NULL);
  return r;
}

// 二分出 mmap 还肯受理的最高地址。MAP_FIXED_NOREPLACE 在那个位置已经有映射时
// 返回 EEXIST 而不是把它顶掉，所以这个试探不会破坏自己的地址空间。
static unsigned long highest_mappable(void) {
  unsigned long lo = 0x1000, hi = 1UL << 63, page = 4096;
  while (hi - lo > page) {
    unsigned long mid = (lo + (hi - lo) / 2) & ~(page - 1);
    void *p = mmap((void *)mid, page, PROT_READ, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE,
                   -1, 0);
    if (p == (void *)mid) { munmap(p, page); lo = mid; }
    else if (p != MAP_FAILED) { munmap(p, page); hi = mid; }
    else if (errno == EEXIST) lo = mid;
    else hi = mid;
  }
  return lo + page;
}

static long kallsym(const char *want, unsigned long *addr) {
  FILE *f = fopen("/proc/kallsyms", "r");
  char name[128];
  unsigned long a;
  char t;
  long found = 0;
  if (!f) return -1;
  while (fscanf(f, "%lx %c %127s", &a, &t, name) == 3)
    if (strcmp(name, want) == 0) { *addr = a; found = 1; break; }
  fclose(f);
  return found;
}

static int has_flag(const char *flag) {
  FILE *f = fopen("/proc/cpuinfo", "r");
  char line[4096];
  int yes = 0;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, "flags", 5) == 0) {
      char pat[32];
      snprintf(pat, sizeof pat, " %s ", flag);
      yes = strstr(line, pat) != NULL;
      break;
    }
  fclose(f);
  return yes;
}

int main(void) {
  unsigned long top = highest_mappable();
  printf("用户态能映射到的最高地址 %#lx，上界 %#lx，合计 %.0f TiB\n", top - 4096, top,
         (double)top / (1UL << 40));
  printf("la57=%d（五级页表）smep=%d smap=%d pti=%d\n", has_flag("la57"), has_flag("smep"),
         has_flag("smap"), has_flag("pti"));

  struct { const char *what; unsigned long a; } probe[] = {
    { "自己栈上的一个字节", (unsigned long)(void *)&top },
    { "用户区上界再往上一页", top },
    { "非正规地址（第 47 位之上不是符号扩展）", 0x0000800000000000UL },
    { "内核直接映射区的起点", 0xffff888000000000UL },
    { "内核代码段所在的那一吉字节", 0xffffffff80000000UL },
  };
  for (size_t i = 0; i < sizeof probe / sizeof probe[0]; i++) {
    int c = try_read(probe[i].a);
    printf("  读 %#018lx（%s）：%s", probe[i].a, probe[i].what,
           c == 0 ? "读得动\n" : "SIGSEGV");
    if (c) printf("，si_code=%d，si_addr=%#lx\n", c, fault_at);
  }

  unsigned long t = 0, et = 0;
  long got = kallsym("_text", &t) > 0 && kallsym("_etext", &et) > 0;
  if (got && t != 0) {
    unsigned long base = 0xffffffff80000000UL;
    printf("kallsyms: _text=%#lx _etext=%#lx，内核代码 %ldMiB，"
           "它在 [%#lx, +1GiB) 里偏了 %ldMiB\n",
           t, et, (long)(et - t) / (1 << 20), base, (long)(t - base) / (1 << 20));
    printf("kernel_text=%#lx offset_mib=%ld aligned_2mib=%d\n", t, (long)(t - base) / (1 << 20),
           (t & 0x1fffff) == 0);
  } else {
    printf("kallsyms: 没有 CAP_SYSLOG，符号地址一律报成 0（kernel/ksyms_common.c 里的"
           " kallsyms_show_value）\n");
    printf("kernel_text=0 offset_mib=-1 aligned_2mib=-1\n");
  }
  printf("top=%#lx user_tib=%.0f\n", top, (double)top / (1UL << 40));
  return 0;
}
