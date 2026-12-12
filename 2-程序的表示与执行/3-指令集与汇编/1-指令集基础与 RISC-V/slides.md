# 指令集基础与 RISC-V

## 一条指令规定了什么

<!-- 大纲 指令集架构与执行模型 -->

::: {.并排 left=54%}
![](fig/machine.svg){width=100%}

```c
  switch (op) {
    case 0x33: if (rd) x[rd] = BITS(inst, 30, 30) ? a - b : a + b; break;
    case 0x13: if (rd) x[rd] = a + immI; break;
    case 0x37: if (rd) x[rd] = immU; break;
    case 0x17: if (rd) x[rd] = here + immU; break;
    case 0x03: if (rd) x[rd] = MEM(a + immI); break;
    case 0x23: MEM(a + immS) = b; break;
    case 0x63: if (f3 ? a != b : a == b) pc = here + immB; break;
    case 0x6f: if (rd) x[rd] = here + 4; pc = here + immJ; break;
    default: stop = 1; why = "illegal";
  }
```
:::

指令集是一台状态机，状态只有 PC、32 个寄存器和存储器。十条指令的解释器用 34 条指令算出 55。

## 同一个状态机的两种实现

::: {.并排 left=56%}
![](fig/impl.svg){width=100%}

```c
typedef struct {                       // 译码一次得到的内部形式，手册里没有它
  uint8_t op, rd, rs1, rs2, alt;       // alt 区分 add 与 sub、beq 与 bne
  int32_t imm;                         // 立即数已经拼好、符号扩展好
} Op;

static Op code[MEMWORDS];              // 以字地址为下标的译码缓存
static uint8_t done[MEMWORDS];         // 这个字是否已经译过码
static long decoded;                   // 一共译码了多少次，它远小于执行的指令条数
```
:::

三千万条指令只译码三次，每条从约 7.9 纳秒降到约 5.8 纳秒；而两边的状态轨迹校验和同为 `709090bfad336bc1`。

## 指令集与微结构的界线

| 写在手册里，程序看得见 | 留给实现，程序看不见 |
|---|---|
| 寄存器有几个、有多宽 | 寄存器堆几个端口、要不要旁路 |
| 指令怎样编码、有多长 | 译码缓存、内部形式、微操作 |
| 存储器模型与字节序 | 缓存分几层、要不要预取 |
| 有没有程序计数器 | 流水线分几级、乱序与推测 |

写进手册的删不掉，实现却可以整个换掉。MIPS 把分支延迟槽写进手册，流水线一深，它就成了删不掉的负担。

## 没有程序计数器的执行模型

::: {.并排 left=52%}
![](fig/dataflow.svg){width=100%}

- 冯·诺依曼模型由 PC 决定先后，数据流模型由操作数是否就绪决定先后
- 数据流没有精确的状态语义，异常与调试都极其困难
- 指令集这一层它没有成功，微结构这一层它极其成功，乱序执行的内部就是数据流
:::

## 机器指令的类型与寻址方式

![](fig/addr.svg){width=88%}

指令的种类各家都差不多，拉开差别的是寻址方式。RISC-V 只给四种，运算指令一律不碰存储器。

## 把另一套指令集的程序翻译过来

<!-- 大纲 CISC、RISC 与设计取舍 -->

::: {.并排 left=52%}
![](fig/dbt.svg){width=100%}

```c
      case TC_ADDX:                                      // 基址加变址加偏移的加法至少五条
        emit(RV_ADD(5, TC_REG(t.i), TC_REG(t.i)));           // 变址乘 2
        emit(RV_ADD(5, 5, 5));                               // 再乘 2，一共乘 4
        emit(RV_ADD(5, 5, b));                               // 加上基址
        if (fits12(t.d)) emit(RV_LW(6, t.d, 5));         // 偏移装得进 12 位就自己带
        else {                                           // 装不下就另外凑出来
          emit_li(6, t.d);
          emit(RV_ADD(5, 5, 6));
          emit(RV_LW(6, 0, 5));
        }
        emit(RV_ADD(r, r, 6));
        break;
```
:::

状态对应得上，翻译就成立。源程序 7 条 26 字节翻译成 15 条 60 字节，两边都在 0x300 存下 55。

## 一条复杂的指令抵几条简单的指令

![](fig/density.svg){width=80%}

tCISC 省下的是指令条数与静态字节，付出的是多周期或者微程序的实现，以及不先译码就不知道下一条在哪里。

## 三十二位里的预算

::: {.并排 left=52%}
![](fig/budget.svg){width=100%}

```c
// 一条 32 位指令的预算这样分，7 位给操作码、3 位给 funct3，
// 每个寄存器字段 w 位，剩下的归立即数。
// 取 w 为 5 时算出 12，正是 RV32I 的 I 型立即数位宽。
static int immbits(int w) { return 32 - 7 - 3 - 2 * w; }

static int fits(int32_t v, int bits) {                       // v 装得进 bits 位的补码吗
  return v >= -(1 << (bits - 1)) && v < (1 << (bits - 1));
}
```
:::

寄存器编号每宽一位，立即数就窄两位。同一段程序在 8、32、64 个寄存器下分别是 10、11、12 条指令。

## 指令集的生态与授权

<!-- 大纲 指令集生态与授权 -->

![](fig/eco.svg){width=72%}

规范与实现各有授权模式。真正难以替代的是工具链、操作系统、函数库与已有的二进制，换指令集的成本几乎全在这里。

## RISC-V 的模块化与寄存器

<!-- 大纲 RISC-V 的指令与编码 -->

![](fig/rv.svg){width=86%}

基础部分定稿后不再改动，新功能一律做成可选扩展。x0 恒为零，大量伪指令因此不占操作码空间。

## 四种核心格式与两个立即数变体

![](fig/format.svg){width=86%}

寄存器字段位置固定，代价由立即数承担。打乱的次序让每一位的来源尽量少，符号位永远取自第 31 位。

## 指令长度与压缩指令

![](fig/vlen.svg){width=88%}

长度编在最低几位上，取第一节就知道该取多长。压缩形式让这段程序从 44 字节降到 28 字节。
