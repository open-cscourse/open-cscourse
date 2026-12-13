/* 第 1 步：词法分析。把源文件切成记号流并打印出来。
   用法：./m1 程序.mc
   每类记号由一条正则一级的规则描述，规则按顺序试，谁先匹配上就用谁。 */
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum {                                         /* 记号的类别 */
  T_EOF, T_INT, T_IDENT, T_KEY, T_PUNCT
};
static const char *kind_name[] = { "eof", "int", "ident", "keyword", "punct" };

/* 关键字就是先按标识符的规则切出来、再查这张表认出来的标识符 */
static const char *keywords[] = {
  "fn", "var", "if", "else", "while", "return", "print", "int", "bool", "true", "false", NULL
};

/* 运算符与分隔符。长的排在前面，否则 "<=" 会被先切成 "<" */
static const char *puncts[] = {
  "==", "!=", "<=", ">=", "+", "-", "*", "/", "%", "<", ">", "=",
  "(", ")", "{", "}", "[", "]", ";", ",", ":", NULL
};

typedef struct {
  int kind;                                    /* 五类之一 */
  long val;                                    /* 整数字面量的值 */
  char text[64];                               /* 记号在源文件里的原文 */
  int line, col;                               /* 位置，诊断要靠它 */
} Token;

#define MAXTOK 4096
static Token tok[MAXTOK];
static int ntok;
static const char *path;

static void die(int line, int col, const char *msg, int ch) {
  fprintf(stderr, "%s:%d:%d: 词法错误：%s '%c'\n", path, line, col, msg, ch);
  exit(1);
}

static void push(int kind, const char *s, int len, long val, int line, int col) {
  if (ntok == MAXTOK) { fprintf(stderr, "记号太多\n"); exit(1); }
  Token *t = &tok[ntok++];
  t->kind = kind;
  t->val = val;
  t->line = line;
  t->col = col;
  if (len > 63) len = 63;
  memcpy(t->text, s, (size_t)len);
  t->text[len] = '\0';
}

/* 扫描一遍源文本。整个词法分析器就是这一个循环，没有任何回溯。 */
static void lex(const char *src) {
  int line = 1, bol = 0;                       /* bol 是当前行第一个字符的下标 */
  for (int i = 0; src[i];) {
    int col = i - bol + 1;
    if (src[i] == '\n') { line++; bol = ++i; continue; }
    if (isspace((unsigned char)src[i])) { i++; continue; }
    if (src[i] == '#') {                       /* 注释从 # 到行尾，直接丢掉 */
      while (src[i] && src[i] != '\n') i++;
      continue;
    }
    if (isdigit((unsigned char)src[i])) {      /* [0-9]+ */
      int j = i;
      long v = 0;
      while (isdigit((unsigned char)src[j])) v = v * 10 + (src[j++] - '0');
      if (isalpha((unsigned char)src[j]) || src[j] == '_')
        die(line, col, "数字后面紧跟着字母", src[j]);
      push(T_INT, src + i, j - i, v, line, col);
      i = j;
      continue;
    }
    if (isalpha((unsigned char)src[i]) || src[i] == '_') {   /* [A-Za-z_][A-Za-z0-9_]* */
      int j = i;
      while (isalnum((unsigned char)src[j]) || src[j] == '_') j++;
      int kind = T_IDENT;
      for (int k = 0; keywords[k]; k++)
        if ((int)strlen(keywords[k]) == j - i && !memcmp(keywords[k], src + i, (size_t)(j - i)))
          kind = T_KEY;
      push(kind, src + i, j - i, 0, line, col);
      i = j;
      continue;
    }
    int matched = 0;
    for (int k = 0; puncts[k] && !matched; k++) {
      size_t n = strlen(puncts[k]);
      if (!strncmp(src + i, puncts[k], n)) {
        push(T_PUNCT, src + i, (int)n, 0, line, col);
        i += (int)n;
        matched = 1;
      }
    }
    if (!matched) die(line, col, "无法识别的字符", src[i]);
  }
  push(T_EOF, "", 0, 0, line, 1);
}

static char *read_file(const char *p) {
  FILE *f = fopen(p, "rb");
  if (!f) { perror(p); exit(1); }
  fseek(f, 0, SEEK_END);
  long n = ftell(f);
  fseek(f, 0, SEEK_SET);
  char *buf = malloc((size_t)n + 1);
  if (!buf || fread(buf, 1, (size_t)n, f) != (size_t)n) { fprintf(stderr, "读文件失败\n"); exit(1); }
  buf[n] = '\0';
  fclose(f);
  return buf;
}

int main(int argc, char **argv) {
  if (argc != 2) { fprintf(stderr, "用法：%s 程序.mc\n", argv[0]); return 1; }
  path = argv[1];
  lex(read_file(path));
  int by_kind[5] = { 0 };
  for (int i = 0; i < ntok; i++) {
    by_kind[tok[i].kind]++;
    printf("%3d:%-3d %-8s %s\n", tok[i].line, tok[i].col, kind_name[tok[i].kind], tok[i].text);
  }
  printf("# 共 %d 个记号：整数 %d，标识符 %d，关键字 %d，运算符与分隔符 %d\n",
         ntok - 1, by_kind[T_INT], by_kind[T_IDENT], by_kind[T_KEY], by_kind[T_PUNCT]);
  return 0;
}
