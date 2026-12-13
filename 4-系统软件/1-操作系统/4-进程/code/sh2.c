/* 第 5 步的收尾：给小 shell 加上管道。
 * 一行先按 | 切成若干段，每段仍按第 4 步的办法切词并认出重定向；
 * 相邻两段之间先 pipe 出一对描述符，前一段的标准输出接写端，后一段的标准输入接读端。
 * 每个子进程都要把用不着的那一端关掉，否则读端永远等不到文件结束。 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/wait.h>

#define MAXARG 64
#define MAXSTAGE 16

static int split(char *line, char **av, char **in, char **out, int *append) {
  int n = 0;
  *in = *out = NULL;
  *append = 0;
  char *save = NULL;
  for (char *w = strtok_r(line, " \t\n", &save); w && n < MAXARG - 1;
       w = strtok_r(NULL, " \t\n", &save)) {
    if (strcmp(w, "<") == 0) *in = strtok_r(NULL, " \t\n", &save);
    else if (strcmp(w, ">") == 0) *out = strtok_r(NULL, " \t\n", &save);
    else if (strcmp(w, ">>") == 0) { *out = strtok_r(NULL, " \t\n", &save); *append = 1; }
    else av[n++] = w;
  }
  av[n] = NULL;
  return n;
}

static int redirect(const char *path, int flags, int target) {
  int fd = open(path, flags, 0644);
  if (fd < 0) { perror(path); return -1; }
  if (fd != target) { dup2(fd, target); close(fd); }
  return 0;
}

/* 跑一条流水线，stage[0..ns-1] 是各段的文本，返回最后一段的退出状态 */
static int pipeline(char **stage, int ns) {
  pid_t kid[MAXSTAGE];
  int prev = -1;                                      /* 上一段留下的读端 */
  for (int i = 0; i < ns; i++) {
    int p[2] = { -1, -1 };
    if (i + 1 < ns && pipe(p) < 0) { perror("pipe"); return -1; }
    char *av[MAXARG], *in, *out;
    int append;
    if (split(stage[i], av, &in, &out, &append) == 0) { av[0] = NULL; }
    kid[i] = fork();
    if (kid[i] == 0) {
      if (prev >= 0) { dup2(prev, 0); close(prev); }   /* 上一段的输出接到标准输入 */
      if (p[1] >= 0) { close(p[0]); dup2(p[1], 1); close(p[1]); }
      if (in && redirect(in, O_RDONLY, 0) < 0) _exit(1);
      if (out && redirect(out, O_WRONLY | O_CREAT | (append ? O_APPEND : O_TRUNC), 1) < 0)
        _exit(1);
      if (!av[0]) _exit(0);
      execvp(av[0], av);
      fprintf(stderr, "%s: 执行不了\n", av[0]);
      _exit(127);
    }
    if (prev >= 0) close(prev);                        /* shell 自己留着的副本要关掉 */
    if (p[1] >= 0) { close(p[1]); prev = p[0]; }
  }
  int st = 0, last = 0;
  for (int i = 0; i < ns; i++) {                       /* 等全部段结束，取最后一段的状态 */
    waitpid(kid[i], &st, 0);
    if (i == ns - 1) last = WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
  }
  return last;
}

int main(void) {
  char line[1024], copy[1024], *stage[MAXSTAGE];
  int last = 0;
  while (1) {
    if (isatty(0)) { fputs("小shell$ ", stderr); fflush(stderr); }
    if (!fgets(line, sizeof line, stdin)) break;
    snprintf(copy, sizeof copy, "%s", line);
    int ns = 0;
    char *save = NULL;
    for (char *s = strtok_r(copy, "|", &save); s && ns < MAXSTAGE;
         s = strtok_r(NULL, "|", &save))
      stage[ns++] = s;
    if (ns == 0) continue;
    char head[1024], *av[MAXARG], *in, *out;
    int append;
    snprintf(head, sizeof head, "%s", stage[0]);
    if (split(head, av, &in, &out, &append) == 0) continue;
    if (ns == 1 && strcmp(av[0], "exit") == 0) break;
    if (ns == 1 && strcmp(av[0], "cd") == 0) {
      if (chdir(av[1] ? av[1] : "/") != 0) perror("cd");
      continue;
    }
    if (ns == 1 && strcmp(av[0], "status") == 0) { printf("%d\n", last); fflush(stdout); continue; }
    last = pipeline(stage, ns);
  }
  return 0;
}
