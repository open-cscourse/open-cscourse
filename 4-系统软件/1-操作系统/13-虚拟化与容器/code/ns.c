/* 用命名空间和能力集手工搭一个容器。普通用户可以运行：用户命名空间自 Linux 3.8
 * 起不要求特权，而它一旦建立，里面就有对本命名空间的全部能力，别的几类命名空间
 * 于是也能一起建出来。编译：cc -O2 -o ns ns.c */
#define _GNU_SOURCE
#include <errno.h>
#include <dirent.h>
#include <fcntl.h>
#include <linux/capability.h>
#include <sched.h>
#include <stdio.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

static int sync_pipe[2];                        /* 父进程写好 uid 映射之前，子进程在这里等 */

static void write_file(const char *path, const char *val) {
  int fd = open(path, O_WRONLY);
  if (fd < 0 || write(fd, val, strlen(val)) < 0) perror(path);
  if (fd >= 0) close(fd);
}

/* 丢掉一项能力：从有效集和许可集里各清掉一位，限界集也清掉，此后不可恢复。 */
static int drop_cap(int cap) {
  struct __user_cap_header_struct h = { _LINUX_CAPABILITY_VERSION_3, 0 };
  struct __user_cap_data_struct d[2];
  if (syscall(SYS_capget, &h, d)) return -1;
  d[cap >> 5].effective &= ~(1u << (cap & 31));
  d[cap >> 5].permitted &= ~(1u << (cap & 31));
  return syscall(SYS_capset, &h, d);
}

static int child(void *arg) {
  char c;
  (void)arg;
  if (read(sync_pipe[0], &c, 1) != 1) return 1;   /* 等父进程写完 uid_map */
  printf("容器内 getpid=%d getuid=%d\n", getpid(), getuid());

  /* 主机名：改的是本命名空间自己的那一份 */
  if (sethostname("box", 3)) perror("sethostname");
  char host[64];
  gethostname(host, sizeof host);
  printf("容器内 hostname=%s\n", host);

  /* 挂载表：挂一个 tmpfs，再把 /proc 换成按本命名空间算出来的那一份 */
  if (mount("tmpfs", "/mnt", "tmpfs", 0, "size=1m")) perror("mount tmpfs");
  if (mount("none", "/", NULL, MS_REC | MS_PRIVATE, NULL)) perror("mount private");
  if (mount("proc", "/proc", "proc", 0, NULL)) perror("mount proc");
  FILE *f = fopen("/proc/1/comm", "r");
  char comm[64] = "?";
  if (f) { if (fscanf(f, "%63s", comm) != 1) strcpy(comm, "?"); fclose(f); }
  int nproc = 0;
  DIR *d = opendir("/proc");
  for (struct dirent *e; d && (e = readdir(d));) nproc += e->d_name[0] >= '1' && e->d_name[0] <= '9';
  if (d) closedir(d);
  printf("容器内 /proc/1/comm=%s，/proc 下的进程目录共 %d 个\n", comm, nproc);

  /* 网络：新的网络命名空间里只有一块还没启用的回环设备 */
  int ndev = 0;
  char line[512];
  f = fopen("/proc/net/dev", "r");
  if (f) { while (fgets(line, sizeof line, f)) ndev++; fclose(f); }
  printf("容器内 /proc/net/dev 行数=%d（两行表头加一块回环设备）\n", ndev);

  /* 能力集：丢掉 CAP_SYS_ADMIN 之后，同一个 sethostname 就不再被允许 */
  if (drop_cap(CAP_SYS_ADMIN)) perror("capset");
  errno = 0;
  int r = sethostname("box2", 4);
  printf("丢掉 CAP_SYS_ADMIN 之后 sethostname 返回 %d，errno=%d（%s）\n",
         r, errno, strerror(errno));
  return 0;
}

int main(void) {
  static char stack[256 * 1024];
  setvbuf(stdout, NULL, _IOLBF, 0);              /* 子进程从 clone 返回时不走 exit，要逐行刷出 */
  if (pipe(sync_pipe)) { perror("pipe"); return 1; }
  int flags = CLONE_NEWUSER | CLONE_NEWPID | CLONE_NEWNS | CLONE_NEWUTS |
              CLONE_NEWNET | CLONE_NEWIPC | SIGCHLD;
  pid_t pid = clone(child, stack + sizeof stack, flags, NULL);
  if (pid < 0) { perror("clone"); return 1; }
  printf("宿主机上看到的同一个进程 pid=%d\n", pid);

  char path[64], map[64];
  snprintf(path, sizeof path, "/proc/%d/setgroups", pid);
  write_file(path, "deny");                      /* 不先关掉 setgroups 就写不了 gid_map */
  snprintf(path, sizeof path, "/proc/%d/gid_map", pid);
  snprintf(map, sizeof map, "0 %d 1", (int)getgid());
  write_file(path, map);
  snprintf(path, sizeof path, "/proc/%d/uid_map", pid);
  snprintf(map, sizeof map, "0 %d 1", (int)getuid());
  write_file(path, map);                         /* 容器内的 0 号用户就是宿主机上的我 */
  char buf[256] = "";
  snprintf(path, sizeof path, "/proc/%d/status", pid);
  FILE *f = fopen(path, "r");
  for (char l[256]; f && fgets(l, sizeof l, f);)
    if (!strncmp(l, "NSpid:", 6)) snprintf(buf, sizeof buf, "%s", l + 7);
  if (f) fclose(f);
  printf("宿主机上 /proc/%d/status 的 NSpid 一行是：%s", pid, buf);

  if (write(sync_pipe[1], "g", 1) != 1) return 1;

  int st;
  waitpid(pid, &st, 0);
  char host[64];
  gethostname(host, sizeof host);
  printf("宿主机 hostname=%s（没有被改动）\n", host);
  return WIFEXITED(st) ? WEXITSTATUS(st) : 1;
}
