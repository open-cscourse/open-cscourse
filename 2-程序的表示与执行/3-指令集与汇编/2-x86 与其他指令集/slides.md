# x86 与其他指令集

## 寄存器的名字和两种汇编语法

<!-- 大纲 x86 的寄存器与语法 -->

![](fig/reg.svg){width=86%}

寄存器的名字一代套一代长出来，64 位模式下默认宽度仍是 32 位。两种汇编语法的操作数次序正好相反。

## 一条指令有多长

<!-- 大纲 x86 的变长指令编码 -->

::: {.并排 left=48%}
![](fig/layout.svg){width=100%}

```c
typedef struct {
  int prefix, rex, opcode, modrm, sib, disp, imm;  // 七段各占多少字节
  int len;                                         // 七段之和，也就是这条指令的长度
  int mod, reg, rm;                                // ModRM 的三个字段，没有 ModRM 时为 -1
  int op1, op2;                                    // 操作码的第一个字节与第二个字节
  const char *why;                                 // 解不出长度时说明原因
} Inst;
```
:::

七段的次序固定，长度都可变，后面几段有多长由前面几段决定。`./s0 v b82a000000` 解出 5 字节，其中 4 字节是立即数。

## 操作数在哪里

::: 上下
![](fig/modrm.svg){width=78%}

```c
static int addr_len(const uint8_t *p, int n, Inst *o) {
  if (n < 1) { o->why = "字节不够，读不到 ModRM"; return 0; }
  o->modrm = 1;
  o->mod = p[0] >> 6; o->reg = (p[0] >> 3) & 7; o->rm = p[0] & 7;
  if (o->mod == 3) return 1;
  if (o->rm == 4) {
    if (n < 2) { o->why = "字节不够，读不到 SIB"; return 0; }
    o->sib = 1;
    if ((p[1] & 7) == 5 && o->mod == 0) o->disp = 4;
  } else if (o->mod == 0 && o->rm == 5) {
    o->disp = 4;
  }
  if (o->mod == 1) o->disp = 1;
  else if (o->mod == 2) o->disp = 4;
  return 1;
}
```
:::

同样三个寄存器、同样一次访存，`8b4510` 是 3 字节，`8b84880000ffff` 是 7 字节，全看寻址方式。

## 给寄存器编号补上一位

::: {.并排 left=52%}
![](fig/rex.svg){width=100%}

```c
  int rexw = 0;
  if ((p[o->prefix] & 0xf0) == 0x40) {
    rexw = (p[o->prefix] >> 3) & 1;
    o->rex = 1;
  }
  int head = o->prefix + o->rex;
```
:::

`40` 到 `4f` 这一行从 `inc`、`dec` 改作 REX 前缀，三个寄存器字段各补一位。`./s2 v 4889e5 89e5` 给出 3 字节与 2 字节。

## 扫一遍真实的编译产物

::: {.并排 left=55%}
![](fig/hist.svg){width=100%}

```c
  if (is_nop(o)) { npad++; padbytes += o->len; return o->len; }
  hist[o->len < 16 ? o->len : 16]++;
  total += o->len;
  // 位移与立即数的长度由前面几段决定，所以定出长度之前必须读进前面这几段
  decide += o->prefix + o->rex + o->opcode + o->modrm + o->sib;
  if (o->prefix) has[0]++;
  if (o->rex) has[1]++;
  if (o->opcode > 1) has[2]++;
  if (o->modrm) has[3]++;
  if (o->sib) has[4]++;
  if (o->disp) has[5]++;
  if (o->imm) has[6]++;
  return o->len;
```
:::

115 条指令 305 字节，平均 2.65 字节，长度集中在 2 到 4 字节。带压缩扩展的 RV64GC 按规范的典型比例是 2.8 到 3.0 字节。

## 密度换来的是串行的取指

![](fig/serial.svg){width=92%}

平均要读进 2.38 个字节才定得出一条指令有多长，而一条指令平均只有 2.65 个字节。取指因此只能一条接一条地认下去。

## 标量浮点的两套寄存器

<!-- 大纲 x87、SSE 与 AVX -->

::: 上下
![](fig/fp.svg){width=74%}

```c
// x87 的八个转义操作码是 d8 到 df，当年这些字节把指令交给另一块协处理器芯片去做。
static int is_x87(const Inst *o) { return o->opcode == 1 && o->op1 >= 0xd8 && o->op1 <= 0xdf; }

// SSE 一族一律以 0f 转义，第二个操作码字节落在下面这几段里；标量与打包、单精度与
// 双精度的区别不在操作码上，而在 66、f2、f3 这几个被借作必需前缀的字节上。
static int is_sse(const Inst *o) {
  if (o->opcode < 2 || o->op1 != 0x0f) return 0;
  int b = o->op2;
  return (b >= 0x10 && b <= 0x17) || (b >= 0x28 && b <= 0x2f) ||
         (b >= 0x50 && b <= 0x7f) || b == 0xc2 || (b >= 0xc4 && b <= 0xc6) || b >= 0xd0;
}

```
:::

同一个 fp.c 走 x87 是 151 字节，走 SSE 是 89 字节。x87 的累加器只有栈顶一个位置，中间值只好存回内存再读回来。

## 从 SSE 到 AVX

![](fig/vex.svg){width=92%}

VEX 把必需前缀、转义字节与 REX 一并压进两三个字节，并腾出一个字段放第三个操作数。`mix` 函数因此从 25 字节降到 21 字节。

## IA32 与 x86-64 的调用约定

<!-- 大纲 IA32 与调用约定 -->

![](fig/abi.svg){width=76%}

同一个 prog.c，x86-64 编出 115 条指令 305 字节，IA32 编出 199 条 550 字节。多出来的几乎全是存回栈上再读回来的访存。

## 为讲清一件事而裁出来的指令集

<!-- 大纲 教学指令集 -->

![](fig/teach.svg){width=62%}

四套指令集各为讲清一件事而裁剪。只有 x86 要让 1978 年编译出来的程序今天还能跑，所以每个决定都原样留着。
