/* 第 3 步：语义分析。在第 2 步的抽象语法树上建符号表、查类型，并报出带行号的诊断。
   用法：./m3 程序.mc
   语法分析只管结构，一个变量有没有声明、两边的类型配不配得上，要到这一步才知道。 */
#include <ctype.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { T_EOF, T_INT, T_IDENT, T_KEY, T_PUNCT };

static const char *keywords[] = {
  "fn", "var", "if", "else", "while", "return", "print", "int", "bool", "true", "false", NULL
};
static const char *puncts[] = {
  "==", "!=", "<=", ">=", "+", "-", "*", "/", "%", "<", ">", "=",
  "(", ")", "{", "}", "[", "]", ";", ",", ":", NULL
};

typedef struct {
  int kind;
  long val;
  char text[64];
  int line, col;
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

static void lex(const char *src) {
  int line = 1, bol = 0;
  for (int i = 0; src[i];) {
    int col = i - bol + 1;
    if (src[i] == '\n') { line++; bol = ++i; continue; }
    if (isspace((unsigned char)src[i])) { i++; continue; }
    if (src[i] == '#') {
      while (src[i] && src[i] != '\n') i++;
      continue;
    }
    if (isdigit((unsigned char)src[i])) {
      int j = i;
      long v = 0;
      while (isdigit((unsigned char)src[j])) v = v * 10 + (src[j++] - '0');
      if (isalpha((unsigned char)src[j]) || src[j] == '_')
        die(line, col, "数字后面紧跟着字母", src[j]);
      push(T_INT, src + i, j - i, v, line, col);
      i = j;
      continue;
    }
    if (isalpha((unsigned char)src[i]) || src[i] == '_') {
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

/* ---- 抽象语法树 ---- */

enum {                                         /* 表达式结点 */
  E_INT, E_BOOL, E_VAR, E_CALL, E_NEG, E_BIN
};
enum {                                         /* 语句结点 */
  S_VAR, S_ASSIGN, S_IF, S_WHILE, S_RETURN, S_PRINT
};

typedef struct Expr Expr;
typedef struct Stmt Stmt;

struct Expr {
  int kind, line;
  long val;                                    /* E_INT 的值，E_BOOL 的 0 或 1 */
  char name[64];                               /* E_VAR 的变量名，E_CALL 的函数名 */
  char op[4];                                  /* E_BIN 的运算符 */
  Expr *a, *b;                                 /* 子表达式；E_CALL 用 args */
  Expr *args[8];
  int nargs;
};

struct Stmt {
  int kind, line;
  char name[64];                               /* S_VAR 与 S_ASSIGN 的变量名 */
  char type[16];                               /* S_VAR 声明的类型 */
  Expr *e;                                     /* 右值、条件或返回值 */
  Stmt *body[64], *els[64];                    /* if 与 while 的两个语句块 */
  int nbody, nels;
};

typedef struct {
  char name[64];
  char ptype[8][16], pname[8][64];
  int nparams;
  char ret[16];
  Stmt *body[128];
  int nbody;
  int nslot;                                   /* 本函数要在栈帧里留几个槽位 */
  int line;
} Func;

#define MAXFUNC 32
static Func func[MAXFUNC];
static int nfunc;
static int pos;                                /* 当前记号的下标，分析器唯一的游标 */

static void *alloc(size_t n) {
  void *p = calloc(1, n);
  if (!p) { fprintf(stderr, "内存不足\n"); exit(1); }
  return p;
}

static Token *cur(void) { return &tok[pos]; }

static int is(const char *s) { return !strcmp(cur()->text, s); }

static void perr(const char *want) {
  fprintf(stderr, "%s:%d:%d: 语法错误：期待 %s，读到 '%s'\n",
          path, cur()->line, cur()->col, want, cur()->text);
  exit(1);
}

static void eat(const char *s) {                /* 吃掉一个指定的记号，不是就报错 */
  if (!is(s)) perr(s);
  pos++;
}

static Expr *parse_expr(void);

/* primary := 整数 | true | false | 标识符 | 标识符 '(' 实参表 ')' | '(' expr ')' */
static Expr *parse_primary(void) {
  Expr *e = alloc(sizeof *e);
  e->line = cur()->line;
  if (cur()->kind == T_INT) {
    e->kind = E_INT;
    e->val = cur()->val;
    pos++;
    return e;
  }
  if (is("true") || is("false")) {
    e->kind = E_BOOL;
    e->val = is("true");
    pos++;
    return e;
  }
  if (is("(")) {
    pos++;
    free(e);
    e = parse_expr();
    eat(")");
    return e;
  }
  if (cur()->kind == T_IDENT) {
    strcpy(e->name, cur()->text);
    pos++;
    if (is("(")) {                              /* 多看一个记号才知道是调用还是变量 */
      e->kind = E_CALL;
      pos++;
      if (!is(")"))
        do {
          if (e->nargs == 8) perr("不超过八个实参");
          e->args[e->nargs++] = parse_expr();
        } while (is(",") && (pos++, 1));
      eat(")");
    } else {
      e->kind = E_VAR;
    }
    return e;
  }
  perr("一个表达式");
  return NULL;
}

/* unary := '-' unary | primary */
static Expr *parse_unary(void) {
  if (is("-")) {
    Expr *e = alloc(sizeof *e);
    e->kind = E_NEG;
    e->line = cur()->line;
    pos++;
    e->a = parse_unary();
    return e;
  }
  return parse_primary();
}

static Expr *bin(const char *op, Expr *a, Expr *b, int line) {
  Expr *e = alloc(sizeof *e);
  e->kind = E_BIN;
  e->line = line;
  strcpy(e->op, op);
  e->a = a;
  e->b = b;
  return e;
}

/* mul := unary (('*'|'/'|'%') unary)*   左递归写成循环，于是左结合 */
static Expr *parse_mul(void) {
  Expr *a = parse_unary();
  while (is("*") || is("/") || is("%")) {
    char op[4];
    int line = cur()->line;
    strcpy(op, cur()->text);
    pos++;
    a = bin(op, a, parse_unary(), line);
  }
  return a;
}

/* add := mul (('+'|'-') mul)*          比 mul 高一层，于是乘除先结合 */
static Expr *parse_add(void) {
  Expr *a = parse_mul();
  while (is("+") || is("-")) {
    char op[4];
    int line = cur()->line;
    strcpy(op, cur()->text);
    pos++;
    a = bin(op, a, parse_mul(), line);
  }
  return a;
}

/* expr := add (比较运算符 add)?        比较不结合，写成最多一次 */
static Expr *parse_expr(void) {
  Expr *a = parse_add();
  if (is("<") || is("<=") || is(">") || is(">=") || is("==") || is("!=")) {
    char op[4];
    int line = cur()->line;
    strcpy(op, cur()->text);
    pos++;
    return bin(op, a, parse_add(), line);
  }
  return a;
}

static void parse_type(char *out) {
  if (!is("int") && !is("bool")) perr("一个类型");
  strcpy(out, cur()->text);
  pos++;
}

static int parse_block(Stmt **out, int cap);

static Stmt *parse_stmt(void) {
  Stmt *s = alloc(sizeof *s);
  s->line = cur()->line;
  if (is("var")) {
    s->kind = S_VAR;
    pos++;
    if (cur()->kind != T_IDENT) perr("变量名");
    strcpy(s->name, cur()->text);
    pos++;
    eat(":");
    parse_type(s->type);
    eat(";");
    return s;
  }
  if (is("return")) {
    s->kind = S_RETURN;
    pos++;
    s->e = parse_expr();
    eat(";");
    return s;
  }
  if (is("print")) {
    s->kind = S_PRINT;
    pos++;
    eat("(");
    s->e = parse_expr();
    eat(")");
    eat(";");
    return s;
  }
  if (is("if")) {
    s->kind = S_IF;
    pos++;
    eat("(");
    s->e = parse_expr();
    eat(")");
    s->nbody = parse_block(s->body, 64);
    if (is("else")) {                           /* 花括号是强制的，于是没有悬挂 else */
      pos++;
      s->nels = parse_block(s->els, 64);
    }
    return s;
  }
  if (is("while")) {
    s->kind = S_WHILE;
    pos++;
    eat("(");
    s->e = parse_expr();
    eat(")");
    s->nbody = parse_block(s->body, 64);
    return s;
  }
  if (cur()->kind == T_IDENT) {
    s->kind = S_ASSIGN;
    strcpy(s->name, cur()->text);
    pos++;
    eat("=");
    s->e = parse_expr();
    eat(";");
    return s;
  }
  perr("一条语句");
  return NULL;
}

static int parse_block(Stmt **out, int cap) {
  eat("{");
  int n = 0;
  while (!is("}")) {
    if (n == cap) perr("更少的语句");
    out[n++] = parse_stmt();
  }
  eat("}");
  return n;
}

static void parse_program(void) {
  while (tok[pos].kind != T_EOF) {
    if (nfunc == MAXFUNC) perr("更少的函数");
    Func *f = &func[nfunc++];
    f->line = cur()->line;
    eat("fn");
    if (cur()->kind != T_IDENT) perr("函数名");
    strcpy(f->name, cur()->text);
    pos++;
    eat("(");
    if (!is(")"))
      do {
        if (f->nparams == 8) perr("不超过八个形参");
        if (cur()->kind != T_IDENT) perr("形参名");
        strcpy(f->pname[f->nparams], cur()->text);
        pos++;
        eat(":");
        parse_type(f->ptype[f->nparams]);
        f->nparams++;
      } while (is(",") && (pos++, 1));
    eat(")");
    eat(":");
    parse_type(f->ret);
    f->nbody = parse_block(f->body, 128);
  }
}

/* ---- 符号表与类型检查 ---- */

typedef struct {
  char name[64];
  char type[16];
  int depth;                                   /* 所在的块有多深，出块时按它弹出 */
  int slot;                                    /* 在栈帧里的第几个槽位，第 4 步要用 */
} Sym;

#define MAXSYM 256
static Sym sym[MAXSYM];
static Sym slog[MAXSYM];
static int nsym, nlog, depth, nslot;
static int nerr;

static void err(int line, const char *fmt, ...) {
  va_list ap;
  fprintf(stderr, "%s:%d: 错误：", path, line);
  va_start(ap, fmt);
  vfprintf(stderr, fmt, ap);
  va_end(ap);
  fputc('\n', stderr);
  nerr++;                                      /* 不停下，接着查后面，一次把问题报全 */
}

/* 从里往外找：同名时内层的声明遮住外层的 */
static Sym *lookup(const char *name) {
  for (int i = nsym - 1; i >= 0; i--)
    if (!strcmp(sym[i].name, name)) return &sym[i];
  return NULL;
}

static void declare(const char *name, const char *type, int line) {
  for (int i = nsym - 1; i >= 0 && sym[i].depth == depth; i--)
    if (!strcmp(sym[i].name, name)) {
      err(line, "变量 %s 在同一个块里声明了两次", name);
      return;
    }
  if (nsym == MAXSYM) { fprintf(stderr, "符号太多\n"); exit(1); }
  Sym *s = &sym[nsym++];
  strcpy(s->name, name);
  strcpy(s->type, type);
  s->depth = depth;
  s->slot = nslot++;
  if (nlog < MAXSYM) slog[nlog++] = *s;        /* 留一份副本，出块后还要打印 */
}

static Func *find_func(const char *name) {
  for (int i = 0; i < nfunc; i++)
    if (!strcmp(func[i].name, name)) return &func[i];
  return NULL;
}

static const char *ERR = "?";                  /* 类型错误的传染体，见过一次就不再重复报 */

static const char *type_of(Expr *e) {
  switch (e->kind) {
    case E_INT: return "int";
    case E_BOOL: return "bool";
    case E_VAR: {
      Sym *s = lookup(e->name);
      if (!s) { err(e->line, "未声明的变量 %s", e->name); return ERR; }
      return s->type;
    }
    case E_NEG: {
      const char *t = type_of(e->a);
      if (t != ERR && strcmp(t, "int")) {
        err(e->line, "取负要求 int，得到 %s", t);
        return ERR;
      }
      return t;
    }
    case E_BIN: {
      const char *x = type_of(e->a), *y = type_of(e->b);
      int cmp = strchr("<>=!", e->op[0]) != NULL;
      if (x == ERR || y == ERR) return ERR;
      if (strcmp(x, "int") || strcmp(y, "int")) {
        err(e->line, "运算符 %s 的两边要求 int，得到 %s 和 %s", e->op, x, y);
        return ERR;
      }
      return cmp ? "bool" : "int";
    }
    case E_CALL: {
      Func *f = find_func(e->name);
      if (!f) { err(e->line, "调用了未定义的函数 %s", e->name); return ERR; }
      if (f->nparams != e->nargs) {
        err(e->line, "函数 %s 要 %d 个参数，给了 %d 个", e->name, f->nparams, e->nargs);
        return ERR;
      }
      for (int i = 0; i < e->nargs; i++) {
        const char *t = type_of(e->args[i]);
        if (t != ERR && strcmp(t, f->ptype[i]))
          err(e->line, "函数 %s 的第 %d 个参数要求 %s，给的是 %s",
              e->name, i + 1, f->ptype[i], t);
      }
      return f->ret;
    }
    default: return ERR;
  }
}

static void need(Expr *e, const char *want, const char *what) {
  const char *t = type_of(e);
  if (t != ERR && strcmp(t, want))
    err(e->line, "%s要求 %s，得到 %s", what, want, t);
}

static void check_stmt(Stmt *s, Func *f);

static void check_block(Stmt **body, int n, Func *f) {
  depth++;                                     /* 进块：记下深度，出块时把本块的符号弹掉 */
  for (int i = 0; i < n; i++) check_stmt(body[i], f);
  while (nsym > 0 && sym[nsym - 1].depth == depth) nsym--;
  depth--;
}

static void check_stmt(Stmt *s, Func *f) {
  switch (s->kind) {
    case S_VAR: declare(s->name, s->type, s->line); break;
    case S_ASSIGN: {
      Sym *v = lookup(s->name);
      if (!v) { err(s->line, "未声明的变量 %s", s->name); type_of(s->e); break; }
      need(s->e, v->type, "赋给变量的值");
      break;
    }
    case S_RETURN: need(s->e, f->ret, "返回值"); break;
    case S_PRINT: need(s->e, "int", "print 的参数"); break;
    case S_IF:
      need(s->e, "bool", "if 的条件");
      check_block(s->body, s->nbody, f);
      check_block(s->els, s->nels, f);
      break;
    case S_WHILE:
      need(s->e, "bool", "while 的条件");
      check_block(s->body, s->nbody, f);
      break;
    default: break;
  }
}

static void check_func(Func *f) {
  nsym = 0;
  depth = 0;
  nslot = 0;
  for (int i = 0; i < f->nparams; i++) declare(f->pname[i], f->ptype[i], f->line);
  check_block(f->body, f->nbody, f);
  f->nslot = nslot;                            /* 栈帧要留几个槽位，这里就定下来了 */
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
  parse_program();
  if (!find_func("main")) { fprintf(stderr, "%s: 错误：没有 main 函数\n", path); return 1; }
  for (int i = 0; i < nfunc; i++) {
    nlog = 0;
    check_func(&func[i]);
    printf("fn %s(): %s  栈帧 %d 槽\n", func[i].name, func[i].ret, func[i].nslot);
    for (int j = 0; j < nlog; j++)
      printf("    槽 %-2d 深度 %d  %-8s %s\n", slog[j].slot, slog[j].depth, slog[j].name, slog[j].type);
  }
  if (nerr) { fprintf(stderr, "# 共 %d 条错误\n", nerr); return 1; }
  printf("# 语义检查通过：%d 个函数\n", nfunc);
  return 0;
}
