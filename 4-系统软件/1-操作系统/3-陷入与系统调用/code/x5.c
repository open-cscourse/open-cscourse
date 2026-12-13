/* 第 5 步：同一件事在本机的 x86-64 Linux 上是怎么做的。
   这个程序不是裸机程序，它在本机编译运行：gcc -O2 -o x5 x5.c
   它只做一件事，把一次系统调用的约定逐项测出来，而不是照着文档抄下来。 */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/auxv.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

/* 系统调用的封装：号放 rax，六个参数依次放 rdi、rsi、rdx、r10、r8、r9，
   返回值在 rax。注意第四个参数用的是 r10 而不是函数调用约定里的 rcx。 */
static long sys6(long nr, long a, long b, long c, long d, long e, long f) {
  register long rax __asm__("rax") = nr;
  register long rdi __asm__("rdi") = a;
  register long rsi __asm__("rsi") = b;
  register long rdx __asm__("rdx") = c;
  register long r10 __asm__("r10") = d;
  register long r8 __asm__("r8") = e;
  register long r9 __asm__("r9") = f;
  __asm__ volatile ("syscall"
                    : "+r"(rax)
                    : "r"(rdi), "r"(rsi), "r"(rdx), "r"(r10), "r"(r8), "r"(r9)
                    : "rcx", "r11", "memory");
  return rax;
}

/* 这一段故意不把 rcx 与 r11 交给编译器管，为的是看清硬件在它们里面留下了什么。 */
static __attribute__((noinline)) long clobbered(long *rcx_out, long *r11_out) {
  long rc, fl, ret;
  __asm__ volatile ("movq $39, %%rax\n\t"      /* 39 号是 getpid */
                    "movq $-1, %%rcx\n\t"      /* 先把两个寄存器填成可辨认的值 */
                    "movq $-1, %%r11\n\t"
                    "syscall\n\t"
                    "movq %%rcx, %0\n\t"
                    "movq %%r11, %1\n\t"
                    "movq %%rax, %2"
                    : "=r"(rc), "=r"(fl), "=r"(ret)
                    :: "rax", "rcx", "r11", "memory");
  *rcx_out = rc, *r11_out = fl;
  return ret;
}

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

/* 跑 n 次取最好的一轮，单位是纳秒每次。 */
static double bench(int kind, long n) {
  double best = 1e9;
  for (int round = 0; round < 5; round++) {
    struct timespec t;
    double a = now();
    for (long i = 0; i < n; i++) {
      if (kind == 0) clock_gettime(CLOCK_MONOTONIC, &t);          /* 走 vDSO */
      else sys6(SYS_clock_gettime, CLOCK_MONOTONIC, (long)&t, 0, 0, 0, 0);
    }
    double per = (now() - a) * 1e9 / n;
    if (per < best) best = per;
  }
  return best;
}

/* 把 vDSO 当成一个普通的共享对象读一遍，看它导出了哪些函数。 */
static void vdso_symbols(unsigned long base) {
  const Elf64_Ehdr *eh = (const Elf64_Ehdr *)base;
  const Elf64_Phdr *ph = (const Elf64_Phdr *)(base + eh->e_phoff);
  const Elf64_Dyn *dyn = 0;
  unsigned long bias = base;
  for (int i = 0; i < eh->e_phnum; i++) {
    if (ph[i].p_type == PT_DYNAMIC) dyn = (const Elf64_Dyn *)(base + ph[i].p_offset);
    if (ph[i].p_type == PT_LOAD) bias = base - ph[i].p_vaddr;
  }
  if (!dyn) return;
  const char *str = 0;
  const Elf64_Sym *sym = 0;
  const unsigned *hash = 0;
  for (; dyn->d_tag != DT_NULL; dyn++) {
    if (dyn->d_tag == DT_STRTAB) str = (const char *)(bias + dyn->d_un.d_ptr);
    if (dyn->d_tag == DT_SYMTAB) sym = (const Elf64_Sym *)(bias + dyn->d_un.d_ptr);
    if (dyn->d_tag == DT_HASH) hash = (const unsigned *)(bias + dyn->d_un.d_ptr);
  }
  if (!str || !sym || !hash) return;
  printf("vDSO 导出的函数：");
  for (unsigned i = 0; i < hash[1]; i++)
    if (sym[i].st_value && ELF64_ST_TYPE(sym[i].st_info) == STT_FUNC)
      printf(" %s", str + sym[i].st_name);
  printf("\n");
}

int main(void) {
  /* 一、同一个请求，库函数与自己写的那条指令结果一样 */
  printf("getpid：库函数 %ld，自己发 syscall %ld\n", (long)getpid(), sys6(39, 0, 0, 0, 0, 0, 0));

  /* 二、硬件在 rcx 与 r11 里留下了什么 */
  long rcx = 0, r11 = 0, pid = clobbered(&rcx, &r11);
  printf("syscall 之后 rcx = %p，r11 = %lx，返回值 %ld\n", (void *)rcx, r11, pid);
  printf("  rcx 落在本函数的代码里：%s；r11 的中断允许位：%d\n",
         (rcx > (long)clobbered && rcx < (long)clobbered + 256) ? "是" : "否",
         (int)((r11 >> 9) & 1));

  /* 三、六个参数都用得上：mmap 要六个 */
  long p = sys6(SYS_mmap, 0, 4096, PROT_READ | PROT_WRITE,
                MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  *(volatile char *)p = 42;
  int back = *(volatile char *)p;
  long un = sys6(SYS_munmap, p, 4096, 0, 0, 0, 0);
  printf("六个参数的 mmap 返回 %p，写进去读出来是 %d，munmap 返回 %ld\n",
         (void *)p, back, un);

  /* 四、出错怎么表示：内核返回负的错误码，库函数把它变成 -1 加 errno */
  long r = sys6(SYS_openat, AT_FDCWD, (long)"/nonexistent-file", O_RDONLY, 0, 0, 0);
  int fd = open("/nonexistent-file", O_RDONLY);
  printf("openat 自己发：返回 %ld；经库函数：返回 %d，errno %d（%s）\n",
         r, fd, errno, strerror(errno));

  /* 五、不进内核就能拿到的那一类调用 */
  unsigned long base = getauxval(AT_SYSINFO_EHDR);
  char line[256] = "", found[64] = "没找到";
  FILE *f = fopen("/proc/self/maps", "r");
  while (f && fgets(line, sizeof line, f))
    if (strstr(line, "[vdso]")) { sscanf(line, "%63s", found); break; }
  if (f) fclose(f);
  printf("辅助向量里的 AT_SYSINFO_EHDR = %p，/proc/self/maps 里的 [vdso] = %s\n",
         (void *)base, found);
  vdso_symbols(base);
  double a = bench(0, 200000), b = bench(1, 200000);
  printf("clock_gettime：走 vDSO %.1f 纳秒，自己发 syscall %.1f 纳秒，差 %.1f 倍\n",
         a, b, b / a);
  return 0;
}
