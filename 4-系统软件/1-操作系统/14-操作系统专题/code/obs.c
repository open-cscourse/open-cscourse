// 本机上不要特权就能用的观测设施，以及唯一一条不要特权就能把程序装进内核的路：
// seccomp 的过滤器。每一项都报出实际的返回值与 errno，做不了的说明缺什么。
#define _GNU_SOURCE
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>
#include <time.h>
#include <unistd.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <linux/audit.h>
#include <linux/bpf.h>
#include <linux/bpf_common.h>
#include <linux/filter.h>
#include <linux/perf_event.h>
#include <linux/seccomp.h>

static double now(void) {
  struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static long sysctl_long(const char *path) {
  FILE *f = fopen(path, "r");
  if (!f) return -1;
  long v = -1;
  if (fscanf(f, "%ld", &v) != 1) v = -1;
  fclose(f);
  return v;
}

// 把 /proc/stat 里的一个累计量采样两次，算出每秒的速率
static void rate(void) {
  long c[2] = {0, 0}, v[2] = {0, 0};
  for (int pass = 0; pass < 2; pass++) {
    FILE *f = fopen("/proc/stat", "r");
    if (!f) return;
    char line[4096];
    while (fgets(line, sizeof line, f)) {
      if (!strncmp(line, "ctxt ", 5)) c[pass] = atol(line + 5);
      if (!strncmp(line, "intr ", 5)) v[pass] = atol(line + 5);
    }
    fclose(f);
    if (!pass) {
      struct timespec ts = { 1, 0 };
      nanosleep(&ts, NULL);
    }
  }
  printf("空闲时本机每秒 %ld 次中断、%ld 次上下文切换\n", v[1] - v[0], c[1] - c[0]);
}

// 一、不要特权就能读到的那些采样点
static void probe_proc(void) {
  long nv = 0, inv = 0;
  FILE *f = fopen("/proc/self/stat", "r");
  if (f) {                                       // 第 10 与 12 个字段是两类缺页
    long v[12]; int n = 0;
    char comm[256];
    if (fscanf(f, "%ld %255s", &v[0], comm) == 2) {
      char st; fscanf(f, " %c", &st);
      for (n = 0; n < 10; n++) if (fscanf(f, "%ld", &v[n]) != 1) break;
      nv = v[6]; inv = v[8];                     // minflt 与 majflt
    }
    fclose(f);
  }
  printf("/proc/self/stat 的次缺页 %ld 主缺页 %ld\n", nv, inv);

  long ctxt = -1, intr = -1;
  f = fopen("/proc/stat", "r");
  if (f) {
    char line[4096];
    while (fgets(line, sizeof line, f)) {
      if (!strncmp(line, "ctxt ", 5)) ctxt = atol(line + 5);
      if (!strncmp(line, "intr ", 5)) intr = atol(line + 5);
    }
    fclose(f);
  }
  printf("/proc/stat 的全系统切换次数 %ld，中断次数 %ld\n", ctxt, intr);

  long long run = -1, wait = -1, slices = -1;
  f = fopen("/proc/self/schedstat", "r");
  if (f) { if (fscanf(f, "%lld %lld %lld", &run, &wait, &slices) != 3) run = -1; fclose(f); }
  printf("/proc/self/schedstat 的在处理器上 %lld 纳秒，等待 %lld 纳秒，时间片 %lld 个\n",
         run, wait, slices);
}

// 二、要特权的那几项，逐个试一次并报出 errno
static void probe_privileged(void) {
  struct perf_event_attr pe;
  memset(&pe, 0, sizeof pe);
  pe.type = PERF_TYPE_HARDWARE;
  pe.size = sizeof pe;
  pe.config = PERF_COUNT_HW_CPU_CYCLES;
  pe.disabled = 1;
  pe.exclude_kernel = 1;
  pe.exclude_hv = 1;
  errno = 0;
  long fd = syscall(SYS_perf_event_open, &pe, 0, -1, -1, 0);
  printf("perf_event_open 自己这个进程：返回 %ld，errno %d（%s）\n",
         fd, fd < 0 ? errno : 0, fd < 0 ? strerror(errno) : "成功");
  if (fd >= 0) close((int)fd);
  printf("perf_event_paranoid = %ld\n", sysctl_long("/proc/sys/kernel/perf_event_paranoid"));

  errno = 0;
  int t = open("/sys/kernel/tracing/trace_pipe", O_RDONLY);
  printf("打开 tracefs 的 trace_pipe：返回 %d，errno %d（%s）\n",
         t, t < 0 ? errno : 0, t < 0 ? strerror(errno) : "成功");
  if (t >= 0) close(t);

  struct bpf_insn insns[2] = {                   // r0 = 0; exit
    { .code = BPF_ALU64 | BPF_MOV | BPF_K, .dst_reg = 0, .imm = 0 },
    { .code = BPF_JMP | BPF_EXIT },
  };
  union bpf_attr attr;
  memset(&attr, 0, sizeof attr);
  attr.prog_type = BPF_PROG_TYPE_SOCKET_FILTER;
  attr.insn_cnt = 2;
  attr.insns = (unsigned long)insns;
  attr.license = (unsigned long)"GPL";
  errno = 0;
  long r = syscall(SYS_bpf, BPF_PROG_LOAD, &attr, sizeof attr);
  printf("bpf 装入一个两条指令的程序：返回 %ld，errno %d（%s）\n",
         r, r < 0 ? errno : 0, r < 0 ? strerror(errno) : "成功");
  if (r >= 0) close((int)r);
  printf("unprivileged_bpf_disabled = %ld\n",
         sysctl_long("/proc/sys/kernel/unprivileged_bpf_disabled"));
}

// 三、seccomp：把一段过滤程序装进内核，每次系统调用都在内核里跑一遍
#define ALLOW BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW)

static int install(struct sock_filter *f, unsigned short n) {
  struct sock_fprog prog = { .len = n, .filter = f };
  if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) return -1;   // 不要特权的前提
  return syscall(SYS_seccomp, SECCOMP_SET_MODE_FILTER, 0, &prog);
}

static double bench_syscall(long iter) {
  double best = 1e30;
  for (int r = 0; r < 5; r++) {
    double t0 = now();
    for (long i = 0; i < iter; i++) syscall(SYS_getppid);
    double d = (now() - t0) / iter * 1e9;
    if (d < best) best = d;
  }
  return best;
}

// 一条长长的白名单：先比较体系结构，再逐个比系统调用号。
// touch_arg 为真时在开头读一次参数，判定因此不再只取决于调用号
static unsigned short build_allowlist(struct sock_filter *f, int ncmp, int touch_arg) {
  unsigned short n = 0;
  f[n++] = (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS,
                                        offsetof(struct seccomp_data, arch));
  f[n++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K,
                                        AUDIT_ARCH_X86_64, 1, 0);
  f[n++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS);
  if (touch_arg) {
    f[n++] = (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS,
                                          offsetof(struct seccomp_data, args[0]));
    f[n++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, 0xFFFFFFFFu, 0, 0);
  }
  f[n++] = (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS,
                                        offsetof(struct seccomp_data, nr));
  for (int i = 0; i < ncmp; i++)                 // 故意都比不中，走完整条链
    f[n++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, 900 + i, 0, 0);
  f[n++] = (struct sock_filter)ALLOW;
  return n;
}

static int child_bench(int code) {
  static struct sock_filter f[4100];
  int ncmp = code < 0 ? -1 : code / 2, touch = code > 0 && (code & 1);
  unsigned short n = ncmp < 0 ? 0 : build_allowlist(f, ncmp, touch);
  if (ncmp >= 0 && install(f, n)) { perror("seccomp"); return 1; }
  printf("过滤器 %d 条指令，%s参数：一次 getppid %.0f 纳秒\n",
         n, touch ? "读" : "不读", bench_syscall(300000));
  return 0;
}

static int child_deny(void) {
  struct sock_filter f[] = {
    BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
    BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, SYS_mkdirat, 1, 0),
    BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, SYS_mkdir, 0, 1),
    BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | (EPERM & SECCOMP_RET_DATA)),
    ALLOW,
  };
  if (install(f, 5)) { perror("seccomp"); return 1; }
  errno = 0;
  int r = mkdir("seccomp-test-dir", 0700);
  printf("装上过滤器之后 mkdir：返回 %d，errno %d（%s）\n",
         r, r < 0 ? errno : 0, r < 0 ? strerror(errno) : "成功");
  errno = 0;
  r = (int)syscall(SYS_getppid);
  printf("同一个过滤器下 getppid：返回 %s\n", r > 0 ? "正常" : "被拦");
  return 0;
}

// 内核自己的验证器：三个坏过滤器各试一次
static int child_bad(void) {
  if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) { perror("prctl"); return 1; }
  struct sock_filter jump_out[] = {
    BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, 0, 100, 0), ALLOW,
  };
  struct sock_filter no_ret[] = {
    BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
  };
  struct sock_filter bad_op[] = {
    BPF_STMT(BPF_LD | BPF_W | BPF_ABS, 4096), ALLOW,
  };
  struct { const char *name; struct sock_filter *f; unsigned short n; } t[] = {
    { "跳转越过末尾", jump_out, 2 },
    { "不以返回结尾", no_ret, 1 },
    { "读取越界的偏移", bad_op, 2 },
  };
  for (int i = 0; i < 3; i++) {
    struct sock_fprog p = { .len = t[i].n, .filter = t[i].f };
    errno = 0;
    long r = syscall(SYS_seccomp, SECCOMP_SET_MODE_FILTER, 0, &p);
    printf("坏过滤器 %s：返回 %ld，errno %d（%s）\n",
           t[i].name, r, r < 0 ? errno : 0, r < 0 ? strerror(errno) : "装上了");
  }
  return 0;
}

static int run(int (*fn)(int), int arg) {
  fflush(NULL);                                  // 子进程用 _exit 退出，不会冲刷缓冲
  pid_t p = fork();
  if (p == 0) { int rc = fn(arg); fflush(stdout); _exit(rc); }
  int st = 0;
  waitpid(p, &st, 0);
  return WIFEXITED(st) ? WEXITSTATUS(st) : -1;
}

static int wrap_deny(int a) { (void)a; return child_deny(); }
static int wrap_bad(int a) { (void)a; return child_bad(); }

int main(void) {
  probe_proc();
  rate();
  probe_privileged();
  printf("bpf_jit_enable = %ld\n", sysctl_long("/proc/sys/net/core/bpf_jit_enable"));
  run(child_bench, -1);                          // 不装过滤器
  run(child_bench, 0);                           // 只比体系结构的最短过滤器
  int sizes[] = { 60, 600, 2000 };
  for (int i = 0; i < 3; i++)
    for (int touch = 0; touch < 2; touch++) run(child_bench, sizes[i] * 2 + touch);
  run(wrap_deny, 0);
  run(wrap_bad, 0);
  return 0;
}
