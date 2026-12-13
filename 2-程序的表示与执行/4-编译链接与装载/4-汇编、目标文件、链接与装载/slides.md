# 汇编、目标文件、链接与装载

## 一条还没有着落的引用

<!-- 大纲 目标文件与 ELF 格式 -->

::: {.并排 left=58%}
![](fig/objfile.svg){width=100%}

```c
extern int scale(int x);
extern int factor;

int *pfactor = &factor;
int result;

void run(void) {
  result = scale(14);
}
```
:::

只汇编不链接，调用 `scale` 的那条指令是 `e8 00 00 00 00`，反汇编读成跳到下一条。符号表说这个名字没有着落，重定位表说该改哪四个字节、按什么公式改。

## 节给链接器看，段给装载器看

![](fig/views.svg){width=78%}

节是链接的单位，段是装载的单位。符号表、调试信息和节头表都不属于任何段，装载时一个字节也不进内存；可执行文件甚至可以没有节头表，程序照跑而工具失明。

## 汇编器填得上文件内的前向引用

<!-- 大纲 汇编器 -->

```text
   0:  eb 01          jmp    3 <ahead>          # 第二遍自己填好了偏移
   2:  90             nop
0000000000000003 <ahead>:
   3:  e8 00 00 00 00 call   8 <ahead+0x5>      # 跨文件，只能留零
            4: R_X86_64_PLT32  elsewhere-0x4
```

第一遍统计每条指令占几个字节并记下每个标号的位置，第二遍生成编码。实测同一段里的文件内跳转一条重定位记录也没有，跨文件的调用才留给链接器。

## 指示符与宏指令不产生指令

```text
.text    .data    .globl    .string    .align      # 只告诉汇编器怎么摆
call     ->  auipc ra, %pcrel_hi(f)                # 一条伪指令展开成两条
             jalr  ra, %pcrel_lo(f)(ra)
```

以点号开头的指示符只说明接下来的内容进哪个节、哪个名字要导出、字符串怎么摆，不生成任何机器码。宏指令则是书写上的便利，展开之后交给链接器的仍然是填好的和没填的那两类字节。

## 符号解析按命令行只扫一趟

<!-- 大纲 静态链接的符号解析与重定位 -->

![](fig/resolve.svg){width=84%}

链接器维护已定义与未解析两个集合，边扫边对消。归档文件只在被扫到的那一刻按当时未解析的名字取成员，所以把 `-lvec` 放在前面，一个成员也取不出来。

## 强符号、弱符号与试探性定义

```text
int g = 100; | int g = 200;        multiple definition of `g'
weak g = 100 | int g = 200;        程序打印 200
weak g = 100 | weak g = 300;       先出现的那个，换次序就从 100 变 300
int g;       -fno-common           nm 标成 B，进 .bss，是强定义
int g;       -fcommon              nm 标成 C，所属节 COM
```

全局符号不许重名，弱符号在有全局定义时让路，两个弱符号就看命令行次序。当今 GCC 默认的 `-fno-common` 把试探性定义直接变成强定义，老代码因此会突然报重复定义。

## 链接器不检查类型，也不认识重载

```text
int a = 1, b = 2;   定义在一个文件里      a=1 b=2
extern double a;    声明在另一个文件里    a=0 b=1072693248   0x3FF00000
```

按 `double` 写下去的八个字节压掉了相邻变量，`-Wall -Wextra` 一声不吭，因为符号表里只有名字、大小和所属节而没有类型。C++ 把形参编进名字补上了这个缺口，`int add(int, int)` 成了 `_Z3addii`，要让 C 链接得上就得用 `extern "C"` 导出。

## 重定位就是按公式算一个数

::: {.并排 left=55%}
![](fig/reloc.svg){width=100%}

```c
        switch (type) {
        case R_X86_64_64:    val = (long)S + A;              how = "S + A";     break;
        case R_X86_64_32:
        case R_X86_64_32S:   val = (long)S + A;              how = "S + A";     break;
        case R_X86_64_PC32:
        case R_X86_64_PLT32: val = (long)S + A - (long)P;    how = "S + A - P"; break;
        default: die("还不支持的重定位类型 %u", (char *)(long)type); return;
        }
```
:::

公式抄自 AMD64 psABI 的重定位类型表。`0x401088 - 4 - 0x401079` 等于 `0xb`，填进去那条 `call` 就指向 `scale` 了。

## 两百行的链接器把三个文件合起来

::: 上下
![](fig/merge.svg){width=92%}

```c
        if (e->defined && !e->weak && bind != STB_WEAK) die("符号 %s 重复定义", nm);
        if (e->defined && !e->weak) continue;
        e->addr = obj[i].place[st[k].st_shndx] + st[k].st_value;
```
:::

按节合并、定地址、解析符号、按公式填值，写出的 8552 字节文件有两个可装载段，运行起来打印 42。`ld` 给每个符号定的地址与它逐个相同。

## 地址是什么时候定下来的

<!-- 大纲 地址绑定与链接脚本 -->

```text
ENTRY(_start)
SECTIONS {
  . = 0x500000;
  .text : { *(.text*) }
  . = ALIGN(0x1000); .data : { *(.data*) *(.bss*) }
}                                   Entry point 0x500000
                                    LOAD 0x500000 R E / LOAD 0x501000 RW
```

链接时绑定地址写死在文件里，加载时绑定推迟到程序被装入的那一刻，运行时绑定推迟到真正用到的那一次。往后推一步，灵活性多一分，开销也多一分。

## 运行地址与加载地址可以分家

```text
.data 0x600000 : AT(_lma) { *(.data*) *(.bss*) }

  Type   Offset    VirtAddr            PhysAddr            FileSiz
  LOAD   0x002000  0x0000000000600000  0x0000000000500092  0x000010
```

数据段烧在只读存储器里而运行时必须搬到可写的内存中，两个地址就不同了。代码模型则决定编译器按多远的距离生成寻址指令，`medlow` 用 `lui`，`medany` 用 `auipc`。

## 静态链接与动态链接的取舍

<!-- 大纲 动态链接与共享库 -->

```text
全静态   758464 字节    正文段 640999    没有 .interp .dynsym .dynamic .plt
动态     15872 字节     正文段   1486    NEEDED libvec.so / libc.so.6
                                        .interp /lib64/ld-linux-x86-64.so.2
```

同一个程序差了 47 倍，涨出来的几乎全是 C 库。动态链接的那一份把库的名字留在文件里，等运行时由动态链接器装进来，于是库可以单独升级。

## 一份代码，四个进程

![](fig/share.svg){width=88%}

四个进程映射同一个 8 MiB 的共享库，驻留集都是 8212 kB，而按共享进程数分摊之后都是 2059 kB。只读页由文件映射而来，物理内存里只有一份；可写的数据页是写时复制的。

## 位置无关代码多出来的那一次间接

::: 上下
![](fig/pic.svg){width=70%}

```c
#ifdef HIDDEN
extern int counter __attribute__((visibility("hidden")));
#else
extern int counter;
#endif

int bump(void) {
  return ++counter;
}
```
:::

默认可见性的全局符号可以被先装入的模块抢占，地址只能先从全局偏移表取出来，访存从两次变成三次。声明成 `hidden` 之后这一次间接就消失了。

## 第一次调用才去问动态链接器

::: 上下
![](fig/plt.svg){width=92%}

```c
  void **got = argc > 1 ? (void **)strtoul(argv[1], NULL, 0) : NULL;
  if (got) printf("调用前 GOT = %p\n", *got);
  printf("scale(14) = %d\n", scale(14));
  if (got) printf("调用后 GOT = %p\n", *got);
```
:::

实测调用前那一项是 0x401046，正是桩代码起点加六个字节；调用后换成了库里的真实地址。`LD_BIND_NOW=1` 让两次读到的都是真实地址。

## 运行时才决定装入哪个库

```c
int main(int argc, char **argv) {
  void *h = dlopen(argc > 1 ? argv[1] : "./libvec.so", RTLD_NOW);
  if (!h) { fprintf(stderr, "dlopen: %s\n", dlerror()); return 1; }
  int (*f)(int) = (int (*)(int))dlsym(h, "scale");
  if (!f) { fprintf(stderr, "dlsym: %s\n", dlerror()); return 1; }
  printf("scale(14) = %d\n", f(14));
  dlclose(h);
  return 0;
}
```

实测这样写出来的程序，`readelf -d` 里看不到对那个库的任何依赖，库名只是运行时才出现的一个字符串。插件与按硬件挑选实现都建立在这组接口上。

## 装进内存的是段，不是节

<!-- 大纲 程序加载与引导 -->

::: 上下
![](fig/load.svg){width=84%}

```c
  printf("AT_PHDR=%#lx AT_PHNUM=%lu AT_ENTRY=%#lx AT_BASE=%#lx\n",
         getauxval(AT_PHDR), getauxval(AT_PHNUM), getauxval(AT_ENTRY), getauxval(AT_BASE));
  char line[512];
  FILE *f = fopen("/proc/self/maps", "r");
  while (fgets(line, sizeof line, f)) fputs(line, stdout);
```
:::

内核按程序头表映射各段并定下权限，文件里没有的那一截清零，这正是 `.bss` 不占文件空间的缘由。符号表与调试信息留在文件里，一个字节也不进内存。

## 第一条指令不在我们的程序里

```text
动态  AT_PHNUM=14  AT_ENTRY=0x401090  AT_BASE=0x7f2d2b4b6000
静态  AT_PHNUM=11  AT_ENTRY=0x401600  AT_BASE=0
ld-linux-x86-64.so.2 的入口 0x1d340，第一条指令在 AT_BASE + 0x1d340
```

`AT_ENTRY` 就是 ELF 头里的入口，也就是 `_start`，可动态链接的程序先把控制交给 `.interp` 指名的那个解释器。它本身是完整的程序，直接用它去运行别的程序也行。

## Shebang 与加电那一刻

```text
#!/bin/echo 解释器收到的参数:
$ ./show.sh x y
解释器收到的参数: ./show.sh x y
```

内核认得的不止 ELF，以 `#!` 开头的文件被转交给第一行写明的解释器，脚本自己的路径插在参数表里。再往下，加电时内存里还没有有效内容，最初的程序只能放在闪存里，由引导加载程序搬到可写的内存再跳过去，或者干脆就地执行。

## 把一次调用改道

<!-- 大纲 库打桩与二进制改写 -->

::: {.并排 left=52%}
```text
$ ./alloc
1
$ LD_PRELOAD=./preload.so ./alloc
[第 1 次 malloc(100)，累计 100 字节]
[第 2 次 malloc(2000)，累计 2100 字节]
[第 3 次 malloc(4096)，累计 6196 字节]
1
```

```c
void *malloc(size_t n) {
  static void *(*real)(size_t);
  if (!real) real = dlsym(RTLD_NEXT, "malloc");
  count++;
  total += (long)n;
  fprintf(stderr, "[第 %ld 次 malloc(%zu)，累计 %ld 字节]\n", count, n, total);
  return real(n);
}
```
:::

谁先满足一个未定义符号谁就生效，于是预加载的这一份盖住了 C 库的 `malloc`，连标准库自己为缓冲区要的那一次也看得见。这既是调试手段也是攻击面。

## 直接改字节

```text
e8 0b 00 00 00   ->   90 90 90 90 90        把一次调用换成空操作
mprotect(page, 4096, PROT_READ | PROT_WRITE | PROT_EXEC)
```

知道了一条指令在文件里的偏移就能静态改写它，归档文件里的成员也一样；程序跑起来之后要先给代码页加上写权限再改。即时编译、热补丁与动态插桩都是这一套，代码注入则是它的反面。
