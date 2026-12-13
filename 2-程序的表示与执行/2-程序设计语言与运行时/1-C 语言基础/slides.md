# C 语言基础

## 四个字节的键装进一个定宽整数

<!-- 大纲 基本类型、控制流与字符串 -->

::: {.并排 left=53%}
![](fig/pack.svg){width=100%}

```c
  for (;;) {
    int c = getchar();
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
      if (len < KMAX) w |= (uint32_t)(c | 0x20) << (8 * len);
      len++;
    } else {
      if (len > 0) {
        words++;
        if (len <= KMAX) bump(w); else dropped++;
        w = 0;
        len = 0;
      }
      if (c == EOF) break;
    }
  }
```
:::

标准只保证 `int` 至少有 16 位，而左移 24 位要求左操作数至少 25 位，所以键必须写成 `uint32_t`。实测 20 万个单词里有 70679 个超过四个字节，这一版只能丢掉它们。

## 键变成以零结尾的字节序列

::: 上下
![](fig/cstr.svg){width=62%}

```c
static size_t my_strlen(const char *s) {
  const char *p = s;
  while (*p != '\0') p++;
  scanned += p - s + 1;
  return (size_t)(p - s);
}
```
:::

长度不记在任何地方，只能一路走到那个零。数组名代表整个数组，`sizeof word` 是 32；赋给指针之后退化成指向首元素的指针，`sizeof p` 是 8，写成数组形参也一样。

## 长度数一遍，还是每查一次表就重数一遍

::: 上下
![](fig/scan.svg){width=50%}

```c
static int lookup_slow(const char *w, size_t len) {
  for (int i = 0; i < NKEY; i++)
    if (my_strlen(key[i]) == len && my_strcmp(key[i], w) == 0) return i;
  return -1;
}

// 同一件事，长度改用启动时数好的 keylen。
static int lookup_fast(const char *w, size_t len) {
  for (int i = 0; i < NKEY; i++)
    if (keylen[i] == len && my_strcmp(key[i], w) == 0) return i;
  return -1;
}
```
:::

两个版本数出来的词频逐项相同，扫过的字节数相差十万倍。在一个 4096 字节的键上，把求长度放进循环条件要扫 16785409 个字节，正好是 $(4096+1)^2$。

## 名字放在哪里、活多久、谁看得见

<!-- 大纲 存储类别、限定符与结构体 -->

::: 上下
![](fig/storage.svg){width=62%}

```c
static void report(const char *tag) {
  static int shown;
  if (!shown++) printf("report#%d ", shown);
  printf("%s words=%lld probes=%ld\n", tag, words, wf_probes());
}
```
:::

`static` 写在函数外面改的是链接，写在函数里面改的是存储期。实测 `nm` 用大小写如实区分了两者，而那个局部静态变量被列成 `.bss` 段里的 `shown.0`。

## 告诉编译器别替我优化这次访存

::: 上下
![](fig/volatile.svg){width=76%}

```c
void dev_kick(void) {
  dev_cmd = 0x01;
  while (dev_status != 0xff) { }
  dev_cmd = 0x20;
  dev_cmd = 0x21;
  dev_cmd = 0x22;
}
```
:::

同一个函数，加上 `volatile` 编出八条指令，每轮都真的去读一次状态寄存器；去掉之后只剩一条跳到自己的 `jmp`，四次写全被删掉。

## 键与表项一次分配出来

::: 上下
![](fig/fam.svg){width=64%}

```c
struct fam_entry {
  uint32_t hash;
  int32_t count;
  uint16_t len;
  char key[];
};
```
:::

柔性数组成员必须是最后一个成员，`sizeof` 当它不存在。22 个不同的键上实测，分开分配要 44 次 `malloc` 和 1056 个字节，合成一次之后是 22 次和 528 个字节。

## 容器只认一组函数指针

<!-- 大纲 函数指针与命令行参数 -->

::: 上下
![](fig/fnptr.svg){width=58%}

```c
struct ops {
  size_t (*len)(const void *key);
  uint32_t (*hash)(const void *key, size_t n);
  int (*equal)(const void *a, const void *b, size_t n);
  void (*show)(const void *key);
};
```
:::

同一套查表代码既装字符串键也装整数键，标准库的 `qsort` 正是这个手法。代价是反汇编里那三条 `call *` 和没能内联的哈希函数，不过整个程序的时间只差了百分之几。

## 命令行上的选项与普通参数

::: 上下
![](fig/argv.svg){width=62%}

```c
  while ((opt = getopt(argc, argv, "hln:m:v")) != -1) {
    switch (opt) {
    case 'l': by_len = 1; break;
    case 'n': topn = atoi(optarg); break;
    case 'm': minlen = atoi(optarg); break;
    case 'v': verbose = 1; break;
    case 'h': usage(argv[0]); return 0;
    default: usage(argv[0]); return 2;
    }
  }
```
:::

说明串里字母后面的冒号表示该选项要带参数，参数的地址放进 `optarg`。实测 `-vn3` 与 `-v -n 3` 给出完全相同的报告，只是 `optind` 一个停在 2 一个停在 4。
