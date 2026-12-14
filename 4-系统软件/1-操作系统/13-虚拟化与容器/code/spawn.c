/* 量一个容器的启动代价：同样是跑一次 /bin/true，一次只 fork，一次连同六类命名空间
 * 一起新建并写好用户映射。用法：spawn plain|ns [次数]。编译：cc -O2 -o spawn spawn.c */
#define _GNU_SOURCE
#include <fcntl.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int sync_pipe[2];

static void write_file(const char *path, const char *val) {
  int fd = open(path, O_WRONLY);
  if (fd >= 0) { ssize_t n = write(fd, val, strlen(val)); (void)n; close(fd); }
}

static int run_true(void *arg) {
  char c;
  (void)arg;
  if (read(sync_pipe[0], &c, 1) != 1) _exit(1);
  execl("/bin/true", "true", (char *)NULL);
  _exit(127);
}

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

int main(int argc, char **argv) {
  int ns = argc > 1 && strcmp(argv[1], "plain");
  int net = argc > 1 && !strcmp(argv[1], "ns");   /* nonet 这一档不建网络命名空间 */
  int reps = argc > 2 ? atoi(argv[2]) : 200;
  static char stack[256 * 1024];
  double t0 = now();
  for (int i = 0; i < reps; i++) {
    if (pipe(sync_pipe)) return 1;
    pid_t pid;
    if (ns) {
      pid = clone(run_true, stack + sizeof stack,
                  CLONE_NEWUSER | CLONE_NEWPID | CLONE_NEWNS | CLONE_NEWUTS |
                      CLONE_NEWIPC | (net ? CLONE_NEWNET : 0) | SIGCHLD, NULL);
      char path[64], map[64];
      snprintf(path, sizeof path, "/proc/%d/setgroups", pid);
      write_file(path, "deny");
      snprintf(path, sizeof path, "/proc/%d/gid_map", pid);
      snprintf(map, sizeof map, "0 %d 1", (int)getgid());
      write_file(path, map);
      snprintf(path, sizeof path, "/proc/%d/uid_map", pid);
      snprintf(map, sizeof map, "0 %d 1", (int)getuid());
      write_file(path, map);
    } else {
      pid = fork();
      if (pid == 0) run_true(NULL);
    }
    if (pid < 0) { perror("clone"); return 1; }
    if (write(sync_pipe[1], "g", 1) != 1) return 1;
    int st;
    waitpid(pid, &st, 0);
    close(sync_pipe[0]), close(sync_pipe[1]);
  }
  printf("%s %d 次，每次 %.2f 毫秒\n", !ns ? "普通进程" : net ? "六类命名空间" : "五类命名空间（不含网络）", reps,
         (now() - t0) / reps * 1e3);
  return 0;
}
