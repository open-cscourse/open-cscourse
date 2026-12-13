/* 第 4 步：用 setjmp 与 longjmp 做错误恢复，并实测跳回去之后哪些局部变量还可信。
   cc -std=c11 -O1 -o s4 s4.c      ./s4 */
#include <ctype.h>
#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>

#ifndef VOL
#define VOL volatile
#endif

static jmp_buf on_error;
static const char *where;

/* 解析的任何一层发现输入不合法，就直接跳回 main，中间几层不必逐级检查返回值。 */
static long parse_digits(const char *s) {
  long v = 0;
  if (!*s) { where = "空的数字"; longjmp(on_error, 1); }
  for (; *s; s++) {
    if (!isdigit((unsigned char)*s)) { where = "不是数字"; longjmp(on_error, 2); }
    v = v * 10 + (*s - '0');
  }
  return v;
}

static long parse_pair(const char *s) {
  const char *comma = s;
  while (*comma && *comma != ',') comma++;
  if (*comma != ',') { where = "缺少逗号"; longjmp(on_error, 3); }
  char head[32];
  int n = (int)(comma - s);
  if (n >= (int)sizeof head) { where = "太长"; longjmp(on_error, 4); }
  for (int i = 0; i < n; i++) head[i] = s[i];
  head[n] = '\0';
  return parse_digits(head) + parse_digits(comma + 1);
}

/* 跳回来之后，四个变量的值各自还作不作数。 */
static void probe(void) {
  int plain = 0;                 /* 自动存储期、非 volatile、setjmp 之后被改过 */
  volatile int kept = 0;         /* 自动存储期、volatile、setjmp 之后被改过 */
  static int persistent = 0;     /* 静态存储期，不在这条规则的管辖范围内 */
  int untouched = 7;             /* 自动存储期、非 volatile，但 setjmp 之后没改过 */
  jmp_buf here;
  if (setjmp(here) == 0) {
    plain = 1;
    kept = 1;
    persistent = 1;
    longjmp(here, 1);
  }
  printf("plain=%d kept=%d persistent=%d untouched=%d\n",
         plain, kept, persistent, untouched);
}

int main(void) {
  const char *input[] = { "12,30", "12;30", "ab,30", "7," };
  /* 循环变量正是上面那条规则管得到的变量，所以声明成 volatile；
     用 -DVOL= 把这个限定词去掉重编一遍，GCC 的 -Wclobbered 就会点名它 */
  for (VOL int i = 0; i < 4; i++) {
    int code = setjmp(on_error);           /* 第一次返回 0，被 longjmp 送回来时返回 val */
    if (code == 0) printf("%s => %ld\n", input[i], parse_pair(input[i]));
    else printf("%s => 第 %d 类错误（%s）\n", input[i], code, where);
  }
  probe();
  return 0;
}
