// 第 2 步：把本机一个进程的地址空间逐段读出来。
// 用法：./m2 maps 逐段列出映射并指出几个变量落在哪一段；./m2 one 只打印几个关键地址；
//       ./m2 aslr [次数] 反复启动自己，量出各段地址的随机位数；./m2 norand 关掉随机化再比。
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/personality.h>
#include <sys/wait.h>
#include <sys/resource.h>
#include <pthread.h>

enum { MAXMAP = 256 };
typedef struct {
  unsigned long lo, hi, off;
  char perm[8], path[256];
  long rss, pss, anon;
} Map;

static Map map[MAXMAP];
static int nmap;
static char exe[256];

static void read_maps(void) {                      // smaps 每段先给出 maps 里的那一行，再给出若干统计量
  FILE *f = fopen("/proc/self/smaps", "r");
  char line[512];
  nmap = 0;
  while (fgets(line, sizeof line, f)) {
    unsigned long lo, hi, off;
    char perm[8], dev[16], path[256] = "";
    unsigned long ino;
    if (sscanf(line, "%lx-%lx %7s %lx %15s %lu %255[^\n]", &lo, &hi, perm, &off, dev, &ino,
               path) >= 6) {
      if (nmap == MAXMAP) break;
      Map *m = &map[nmap++];
      *m = (Map){ lo, hi, off, { 0 }, { 0 }, 0, 0, 0 };
      strcpy(m->perm, perm);
      char *p = path;
      while (*p == ' ') p++;
      snprintf(m->path, sizeof m->path, "%s", p);
    } else if (nmap > 0) {
      long v;
      if (sscanf(line, "Rss: %ld", &v) == 1) map[nmap - 1].rss = v;
      else if (sscanf(line, "Pss: %ld", &v) == 1) map[nmap - 1].pss = v;
      else if (sscanf(line, "Anonymous: %ld", &v) == 1) map[nmap - 1].anon = v;
    }
  }
  fclose(f);
}

static const char *kind(const Map *m) {            // 按权限、文件名和是不是匿名给每一段起个名字
  if (m->path[0] == '[') return m->path;
  if (strcmp(m->path, exe) == 0) {
    if (strcmp(m->perm, "r-xp") == 0) return "本程序的代码";
    if (strcmp(m->perm, "rw-p") == 0) return "本程序的可写数据与 bss";
    return m->off == 0 ? "本程序的 ELF 头与只读数据" : "本程序的只读数据（含重定位后只读段）";
  }
  if (m->path[0] == '/') {
    if (strcmp(m->perm, "---p") == 0) return "共享库里的保护间隙";
    if (strcmp(m->perm, "r-xp") == 0) return "共享库的代码";
    if (strcmp(m->perm, "rw-p") == 0) return "共享库的可写数据";
    return "共享库的只读部分";
  }
  return "匿名映射";
}

static unsigned long probe_mmap(void) {            // 向内核要一页，看它落在哪里
  void *p = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  return (unsigned long)p;
}

static const int rodata_const = 0x5a5a;            // 落在只读数据段
static int data_var = 1;                           // 落在可写数据段
static int bss_var;                                // 落在 bss，与可写数据段同一段映射

static int which(unsigned long a) {
  for (int i = 0; i < nmap; i++)
    if (a >= map[i].lo && a < map[i].hi) return i;
  return -1;
}

static void key_addrs(unsigned long *v) {          // 五个关键地址：程序、堆、匿名映射、栈、vDSO
  read_maps();
  v[0] = v[1] = v[2] = v[3] = v[4] = 0;
  v[2] = probe_mmap();
  read_maps();
  for (int i = 0; i < nmap; i++) {
    if (!v[0] && strcmp(map[i].path, exe) == 0) v[0] = map[i].lo;
    if (strcmp(map[i].path, "[heap]") == 0 && !v[1]) v[1] = map[i].lo;
    if (strcmp(map[i].path, "[stack]") == 0) v[3] = map[i].hi;
    if (strcmp(map[i].path, "[vdso]") == 0) v[4] = map[i].lo;
  }
}

// 线程栈由库自己 mmap 出来，并在它的低端留一页没有任何权限的保护页，
// 栈写穿的时候踩到的是这一页，当场报错，而不是悄悄改坏下面那一段的内容。
static void *thr(void *arg) {
  int local = 0;
  *(unsigned long *)arg = (unsigned long)(void *)&local;
  pthread_attr_t at;
  size_t gsz = 0, ssz = 0;
  void *sa = NULL;
  pthread_getattr_np(pthread_self(), &at);
  pthread_attr_getguardsize(&at, &gsz);
  pthread_attr_getstack(&at, &sa, &ssz);
  printf("\nthread_stack=%#lx..%#lx size=%ldK guardsize=%ldK\n", (unsigned long)sa,
         (unsigned long)sa + ssz, (long)ssz / 1024, (long)gsz / 1024);
  return NULL;
}

static void thread_stack(void) {
  unsigned long local = 0;
  pthread_t id;
  if (pthread_create(&id, NULL, thr, &local)) return;
  pthread_join(id, NULL);
  read_maps();
  int k = which(local);
  if (k > 0)
    printf("  局部变量 %#lx 落在 %s 段，它下面一段是 %s，共 %ldK\n", local, map[k].perm,
           map[k - 1].perm, (long)(map[k - 1].hi - map[k - 1].lo) / 1024);
}

static int cmd_maps(void) {
  void *heap = malloc(64 * 1024);
  unsigned long anon = probe_mmap();
  int stack_var = 0;
  read_maps();
  long total = 0, rss = 0;
  printf("%-18s %-5s %9s %7s %7s  %s\n", "地址范围", "权限", "大小", "Rss", "Pss", "这是什么");
  for (int i = 0; i < nmap; i++) {
    Map *m = &map[i];
    total += (long)(m->hi - m->lo) / 1024, rss += m->rss;
    const char *b = strrchr(m->path, '/');
    printf("%012lx-%06lx %-5s %7ldK %6ldK %6ldK  %s%s%s\n", m->lo, m->hi & 0xffffff, m->perm,
           (long)(m->hi - m->lo) / 1024, m->rss, m->pss, kind(m), b ? " " : "", b ? b + 1 : "");
  }
  struct { const char *what; unsigned long a; } probe[] = {
    { "一条指令（main 的地址）", (unsigned long)(void *)cmd_maps },
    { "一个字符串常量", (unsigned long)(void *)&rodata_const },
    { "一个有初值的全局变量", (unsigned long)(void *)&data_var },
    { "一个没有初值的全局变量", (unsigned long)(void *)&bss_var },
    { "malloc 来的 64 KiB", (unsigned long)heap },
    { "mmap 来的一页", anon },
    { "一个局部变量", (unsigned long)(void *)&stack_var },
  };
  puts("");
  for (size_t i = 0; i < sizeof probe / sizeof probe[0]; i++) {
    int k = which(probe[i].a);
    printf("  %-26s %#014lx  %s %s\n", probe[i].what, probe[i].a,
           k < 0 ? "?" : map[k].perm, k < 0 ? "不在任何映射里" : kind(&map[k]));
  }
  // 主线程的栈下面不是一段映射而是一个空洞：内核在 mm/mmap.c 里把它叫作 stack_guard_gap，
  // 默认 256 个页面，栈往下长的时候不许碰到它下面那一段映射，所以 maps 里看不见它。
  int si = -1;
  for (int i = 0; i < nmap; i++) if (strcmp(map[i].path, "[stack]") == 0) si = i;
  struct rlimit rl;
  getrlimit(RLIMIT_STACK, &rl);
  printf("\nmaps=%d vsize=%ldK rss=%ldK stack=%ldK rlimit=%ldK hole_below_stack=%ldM\n", nmap,
         total, rss, si < 0 ? -1 : (long)(map[si].hi - map[si].lo) / 1024,
         (long)rl.rlim_cur / 1024,
         si > 0 ? (long)(map[si].lo - map[si - 1].hi) / 1048576 : -1);
  thread_stack();
  free(heap);
  return 0;
}

static int bits_varying(unsigned long *v, int n, int *lo_bit, int *hi_bit) {
  unsigned long diff = 0;
  for (int i = 1; i < n; i++) diff |= v[i] ^ v[0];
  *lo_bit = *hi_bit = -1;
  for (int b = 0; b < 64; b++)
    if (diff >> b & 1) { if (*lo_bit < 0) *lo_bit = b; *hi_bit = b; }
  return *lo_bit < 0 ? 0 : *hi_bit - *lo_bit + 1;
}

static int cmd_aslr(int n, int norand) {
  static const char *name[5] = { "程序代码段", "堆", "匿名映射", "栈顶", "vDSO" };
  unsigned long (*s)[5] = calloc((size_t)n, sizeof *s);
  for (int i = 0; i < n; i++) {
    int fd[2];
    if (pipe(fd)) return 1;
    pid_t pid = fork();
    if (pid == 0) {
      close(fd[0]);
      dup2(fd[1], 1);
      if (norand) personality(ADDR_NO_RANDOMIZE);  // 这一位会被 execve 继承下去
      char *av[] = { exe, (char *)"one", NULL };
      execv(exe, av);
      _exit(127);
    }
    close(fd[1]);
    char buf[256] = "";
    ssize_t got = read(fd[0], buf, sizeof buf - 1);
    (void)got;
    close(fd[0]);
    waitpid(pid, NULL, 0);
    if (sscanf(buf, "%lx %lx %lx %lx %lx", &s[i][0], &s[i][1], &s[i][2], &s[i][3],
               &s[i][4]) != 5)
      return 1;
  }
  printf("runs=%d randomize_va_space=%s\n", n, norand ? "disabled" : "on");
  int bits[6] = { 0 };
  for (int k = 0; k < 5; k++) {
    unsigned long col[1024], lo = ~0UL, hi = 0;
    int distinct = 0;
    for (int i = 0; i < n; i++) {
      col[i] = s[i][k];
      if (col[i] < lo) lo = col[i];
      if (col[i] > hi) hi = col[i];
      int seen = 0;
      for (int j = 0; j < i; j++) if (col[j] == col[i]) seen = 1;
      if (!seen) distinct++;
    }
    int lb, hb;
    bits_varying(col, n, &lb, &hb);
    double pages = (double)(hi - lo) / 4096;
    bits[k] = pages > 0 ? (int)(log2(pages) + 0.5) : 0;
    printf("  %-12s distinct=%3d range=%10.1fMiB pages=%.3e log2=%5.2f lowbit=%2d\n", name[k],
           distinct, (double)(hi - lo) / 1048576, pages, pages > 0 ? log2(pages) : 0.0, lb);
  }
  // 堆的位置是在程序代码段的基础上再随机一次的，减掉程序的基址才看得出它自己那几位。
  unsigned long rel[1024];
  for (int i = 0; i < n; i++) rel[i] = s[i][1] - s[i][0];
  unsigned long rlo = ~0UL, rhi = 0;
  for (int i = 0; i < n; i++) {
    if (rel[i] < rlo) rlo = rel[i];
    if (rel[i] > rhi) rhi = rel[i];
  }
  int lb, hb;
  bits_varying(rel, n, &lb, &hb);
  double rp = (double)(rhi - rlo) / 4096;
  bits[5] = rp > 0 ? (int)(log2(rp) + 0.5) : 0;
  printf("  %-12s             range=%10.1fMiB pages=%.3e log2=%5.2f lowbit=%2d\n",
         "堆减程序基址", (double)(rhi - rlo) / 1048576, rp, rp > 0 ? log2(rp) : 0.0, lb);
  printf("bits exe=%d heap=%d mmap=%d stack=%d vdso=%d heap_rel=%d\n", bits[0], bits[1], bits[2],
         bits[3], bits[4], bits[5]);
  free(s);
  return 0;
}

int main(int argc, char **argv) {
  ssize_t k = readlink("/proc/self/exe", exe, sizeof exe - 1);
  if (k > 0) exe[k] = 0;
  const char *cmd = argc > 1 ? argv[1] : "maps";
  if (strcmp(cmd, "one") == 0) {
    unsigned long v[5];
    key_addrs(v);
    printf("%lx %lx %lx %lx %lx\n", v[0], v[1], v[2], v[3], v[4]);
    return 0;
  }
  if (strcmp(cmd, "aslr") == 0) return cmd_aslr(argc > 2 ? atoi(argv[2]) : 50, 0);
  if (strcmp(cmd, "norand") == 0) return cmd_aslr(argc > 2 ? atoi(argv[2]) : 5, 1);
  return cmd_maps();
}
