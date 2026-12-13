/* 第 4 步：用 fork、exec、wait 加重定向写一个能跑外部命令的 shell。
 * 每读一行就切成词，认出 < 与 > 两个重定向符，其余的词当作命令和它的参数。
 * 重定向只在子进程里做，所以 shell 自己的标准输入输出不受影响。 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/wait.h>

#define MAXARG 64

/* 把一行切成词，认出重定向，返回参数个数；*in 和 *out 为重定向的目标文件名 */
static int split(char *line, char **av, char **in, char **out, int *append) {
  int n = 0;
  *in = *out = NULL;
  *append = 0;
  for (char *w = strtok(line, " \t\n"); w && n < MAXARG - 1; w = strtok(NULL, " \t\n")) {
    if (strcmp(w, "<") == 0) *in = strtok(NULL, " \t\n");
    else if (strcmp(w, ">") == 0) *out = strtok(NULL, " \t\n");
    else if (strcmp(w, ">>") == 0) { *out = strtok(NULL, " \t\n"); *append = 1; }
    else av[n++] = w;
  }
  av[n] = NULL;
  return n;
}

/* 在子进程里把描述符挪到 0 或 1 上，父进程的描述符一个也不动 */
static int redirect(const char *path, int flags, int target) {
  int fd = open(path, flags, 0644);
  if (fd < 0) { perror(path); return -1; }
  if (fd != target) { dup2(fd, target); close(fd); }
  return 0;
}

static int run(char **av, char *in, char *out, int append) {
  pid_t kid = fork();
  if (kid < 0) { perror("fork"); return -1; }
  if (kid == 0) {
    if (in && redirect(in, O_RDONLY, 0) < 0) _exit(1);
    if (out && redirect(out, O_WRONLY | O_CREAT | (append ? O_APPEND : O_TRUNC), 1) < 0) _exit(1);
    execvp(av[0], av);                                /* 自己查 PATH 的那个版本 */
    fprintf(stderr, "%s: 执行不了\n", av[0]);
    _exit(127);
  }
  int st = 0;
  waitpid(kid, &st, 0);                               /* 等它结束，再打下一个提示符 */
  return WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
}

int main(void) {
  char line[1024], *av[MAXARG], *in, *out;
  int append, last = 0;
  while (1) {
    if (isatty(0)) { fputs("小shell$ ", stderr); fflush(stderr); }
    if (!fgets(line, sizeof line, stdin)) break;
    char copy[1024];
    snprintf(copy, sizeof copy, "%s", line);
    if (split(copy, av, &in, &out, &append) == 0) continue;
    if (strcmp(av[0], "exit") == 0) break;
    if (strcmp(av[0], "cd") == 0) {                   /* 改的是 shell 自己的工作目录，不能 fork */
      if (chdir(av[1] ? av[1] : "/") != 0) perror("cd");
      continue;
    }
    if (strcmp(av[0], "status") == 0) { printf("%d\n", last); fflush(stdout); continue; }
    last = run(av, in, out, append);
  }
  return 0;
}
