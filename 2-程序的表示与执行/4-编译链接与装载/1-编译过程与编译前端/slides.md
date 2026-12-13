# 编译过程与编译前端

## 提前编译、解释与即时编译

<!-- 大纲 编译器概论与三段式结构 -->

![](fig/aotjit.svg){width=96%}

区别不在谁更快，而在翻译发生在什么时候。提前编译的产物只认一种指令集和一个操作系统；解释执行换机器只要换解释器；即时编译在运行中才翻译，因而能按实际走到的分支和实际的处理器型号选代码。

## 三段式结构与每一段交出什么

![](fig/phases.svg){width=100%}

要支持 $m$ 门语言和 $n$ 种机器，一段式要写 $m \times n$ 个编译器，三段式只要写 $m$ 个前端加 $n$ 个后端。前端交出语法树，中端交出中间表示，后端交出汇编。

## 四个阶段，四份可以看见的产物

<!-- 大纲 从源代码到可执行文件 -->

![](fig/stages.svg){width=100%}

十七行的源文件预处理之后涨到 1934 行、48753 字节，一共读了 57 个文件；编译压回 61 行汇编；汇编之后第一次出现二进制的节；链接把 `printf` 和启动代码补齐。

## 宏替换是文本替换，不是函数调用

::: {.并排 left=52%}
![](fig/macro.svg){width=100%}

```c
#define SQUARE(x) ((x) * (x))

static int calls;

static int next(void) {
  calls++;
  return calls;
}

static int square(int x) {
  return x * x;
}

int main(void) {
  calls = 0;
  int a = square(next());
  printf("函数版 square(next()) = %d，next 被调用 %d 次\n", a, calls);
  calls = 0;
  int b = SQUARE(next());
  printf("宏版 SQUARE(next()) = %d，next 被调用 %d 次\n", b, calls);
  return 0;
}
```
:::

函数版把实参求值一次，`next` 只被调用一次；宏版展开成 `((next()) * (next()))`，`next` 被调用两次。预处理器不认识 C 的语法，它看见的只是字符和记号。

## 同一份源代码编到另一种指令集

![](fig/cross.svg){width=100%}

平台由指令集、操作系统、C 库与 ABI 共同确定，`gcc -dumpmachine` 报的正是这个名字。实测本机的编译器预定义 400 条宏，RISC-V 那一侧 365 条，条件编译靠它们认出自己在哪个平台上。

## 把源文件切成记号流

<!-- 大纲 自己做一个最小的编译器 -->

::: {.并排 left=44%}
![](fig/tokens.svg){width=100%}

```c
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
```
:::

关键字是先按标识符的规则切出来、再查表认出来的。整个分析器是一个从头走到尾、一次也不回头的循环，实测 60 行的 `fib.mc` 切出 284 个记号。

## 单词用正则够，句子不够

::: {.并排 left=58%}
![](fig/regex.svg){width=100%}

```c
/* 运算符与分隔符。长的排在前面，否则 "<=" 会被先切成 "<" */
static const char *puncts[] = {
  "==", "!=", "<=", ">=", "+", "-", "*", "/", "%", "<", ">", "=",
  "(", ")", "{", "}", "[", "]", ";", ",", ":", NULL
};
```
:::

记号内部没有嵌套，有限个状态就够认；括号的嵌套深度却可以无限增长，有限状态机记不住还欠着几个右括号。分界就在有没有嵌套。

## 一条产生式对应一个分析函数

::: {.并排 left=52%}
![](fig/grammar.svg){width=100%}

```c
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
```
:::

递归下降的函数之间的调用关系与产生式的引用关系一模一样，分析器几乎可以照着文法抄出来。它要求文法基本是 LL(1) 的，只看下一个记号就知道走哪条产生式。

## 优先级与结合性落在树的形状上

::: {.并排 left=36%}
![](fig/ast.svg){width=100%}

```c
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
```
:::

最后一步做的运算在根上。实测 `fib.mc` 的 284 个记号建成 123 个结点，括号与分号只为分隔而存在，不进树。

## 符号表随块压栈弹栈

::: {.并排 left=38%}
![](fig/scope.svg){width=100%}

```c
static void check_block(Stmt **body, int n, Func *f) {
  depth++;                                     /* 进块：记下深度，出块时把本块的符号弹掉 */
  for (int i = 0; i < n; i++) check_stmt(body[i], f);
  while (nsym > 0 && sym[nsym - 1].depth == depth) nsym--;
  depth--;
}
```
:::

查名字从栈顶往栈底找，内层的声明自然遮住外层的同名声明。实测 `fib_iter` 的五个变量分布在三层深度上，各占栈帧里的一个槽位。

## 语法挑不出毛病的程序，语义能

::: 上下
![](fig/diag.svg){width=78%}

```c
  n = total + 1;              # total 从来没有声明过
  if (n) {                    # 条件要 bool，这里是 int
    print(flag);              # print 要 int，这里是 bool
  }
  n = add(1);                 # add 要两个参数
  n = flag + 1;               # bool 不能参加加法
  var n: bool;                # 同一个块里把 n 声明了第二次
```
:::

`bad.mc` 这六处语法全部合法，`m2` 一句话也没说，`m3` 一次把六条连同行号全报出来。报完一条不停下，否则用户每修一个错就要重编一遍。

## 表达式求值与栈帧

::: {.并排 left=48%}
![](fig/frame.svg){width=100%}

```c
    case E_BIN: {
      gen_expr(e->b);                           /* 右边先算，结果压栈 */
      spush();
      gen_expr(e->a);                           /* 左边算在 %rax 里 */
      spop("%rcx");
      switch (e->op[0]) {
        case '+': emit("addq %%rcx, %%rax"); return;
        case '-': emit("subq %%rcx, %%rax"); return;
        case '*': emit("imulq %%rcx, %%rax"); return;
        case '/': emit("cqto"); emit("idivq %%rcx"); return;
        case '%': emit("cqto"); emit("idivq %%rcx"); emit("movq %%rdx, %%rax"); return;
        default: break;
      }
```
:::

结果一律留在 `%rax` 里，左右两边抢同一个寄存器，于是右边先算、算完压栈。`call` 之前栈指针必须是 16 的倍数，压了奇数个八字节就补一格。

## 条件与循环变成标签和跳转

::: {.并排 left=46%}
![](fig/control.svg){width=100%}

```c
    case S_WHILE: {
      int l = nlabel++;
      label(".Lbegin%d:", l);
      gen_expr(s->e);
      emit("cmpq $0, %%rax");
      emit("je .Lend%d", l);
      gen_block(s->body, s->nbody, f);
      emit("jmp .Lbegin%d", l);
      label(".Lend%d:", l);
      return;
    }
```
:::

条件取反之后配一条前向跳转和一条后向跳转，标签由计数器发号保证唯一。编出来的程序与同一算法的 C 版本输出逐字节相同，静态指令 245 条对 `gcc -O0` 的 130 条。

## 数组的地址由一条 leaq 算出来

::: {.并排 left=46%}
![](fig/array.svg){width=100%}

```c
    case E_INDEX: {                             /* 取出 a[i]：先算下标，再按地址取数 */
      Sym *s = must(e->name);
      gen_expr(e->a);
      emit("leaq %d(%%rbp), %%rcx", -8 * (s->slot + s->size));
      emit("movq (%%rcx,%%rax,8), %%rax");      /* 比例因子 8 正好是一个元素的字节数 */
      return;
    }
```
:::

`var a: [int; 50];` 在栈帧里连占五十个槽位。筛法加冒泡排序那个程序编出 295 条指令、栈帧 496 字节，输出与 C 版本逐字节相同；下标不检查越界。

## 对象、方法，以及还差的那一部分

![](fig/objects.svg){width=78%}

方法就是多一个参数的普通函数，目标对象当作第一个实参。793 行 C 写出来的编译器到此为止，还差的是中间表示与优化、指令选择与寄存器分配、汇编与链接。
