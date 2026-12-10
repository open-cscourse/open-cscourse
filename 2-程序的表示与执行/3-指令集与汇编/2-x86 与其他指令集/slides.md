# x86 与其他指令集

## 本小节要回答的问题

- `%rax`/`%eax`/`%ax`/`%al` 为什么是一族名字？
- x86 指令为什么 1 到 15 字节不等？怎么切分、怎么解码？
- 浮点为什么有 x87 和 SSE 两套寄存器？
- 32 位代码为什么满屏 `push`？
- 对照：MIPS、LC-3、Y86-64、Hack
- 不在这里：特权级与异常见“特权架构与异常”；SIMD 打包运算见“向量、矩阵与自定义扩展”

## x86 寄存器、语法与数据传送

## 一切怪异来自向后兼容

- 1978 8086：16 位，`ax bx cx dx sp bp si di`，实模式段寻址
- 1985 80386：扩到 32 位，前缀 `e`，称 IA32
- Itanium（IA64）不兼容、失败；AMD64（2003 Opteron）胜出 → x86-64
- x86-64：前缀 `r`，新增 `r8`–`r15`，共 16 个通用寄存器
- 写 8/16 位只改低位；**写 32 位会把高 32 位清零**
- `rip`、`rflags` 不是通用寄存器

## AT&T 与 Intel 语法、mov 与寻址

| | AT&T（GNU 默认） | Intel（手册） |
|---|---|---|
| 顺序 | 源, 目的 | 目的, 源 |
| 符号 | `%rax`、`$10` | `rax`、`10` |
| 内存 | `D(Rb,Ri,S)` | `[Rb+Ri*S+D]` |
| 宽度 | 后缀 `b w l q` | 推断或 `dword ptr` |

- `mov`：目的不能是立即数，不能内存到内存；64 位立即数只有 `movabsq`
- 扩展传送：`movz*` 零扩展、`movs*` 符号扩展、`cltq`
- 地址 $D + R[R_b] + S \cdot R[R_i]$，$S \in \{1,2,4,8\}$；`lea` 只算不访存、不改条件码

## x86 指令编码、浮点与 IA32

## 为什么长短不一：四层兼容

- 8086：常用指令压成 1 字节，寄存器号嵌在操作码里（`push` = `50+r`）
- 操作码不够：`0f` 转义，后来 `0f 38`、`0f 3a`
- 80386：同一操作码默认 32 位，`66` 前缀切回 16 位，`67` 改地址宽度
- x86-64：REX 前缀；AVX：VEX；AVX-512：EVEX
- 最长 15 字节，超出则异常

## 指令的一般格式

| 部分 | 字节 | 作用 |
|---|---|---|
| 传统前缀 | 0–4 | `lock`、`rep`、段超越、`66`、`67` |
| REX | 0–1 | 64 位模式：W R X B |
| 操作码 | 1–3 | `xx` / `0f xx` / `0f 38 xx` / `0f 3a xx` |
| ModR/M | 0–1 | 寄存器 + 寄存器或内存 |
| SIB | 0–1 | 比例、变址、基址 |
| 位移 / 立即数 | 0–4（个别 8） | 小端序 |

- 前面的字节决定后面有什么 → 切分唯一
- 前缀与操作码首字节取值不相交；代价：`40`–`4f` 原是 `inc`/`dec`

## ModR/M：对谁做

```
 7 6 | 5 4 3 | 2 1 0
 mod |  reg  |  r/m
```

- `mod=11`：r/m 是寄存器；`00/01/10`：内存，位移 0/1/4 字节
- 编号：`000 rax, 001 rcx, 010 rdx, 011 rbx, 100 rsp, 101 rbp, 110 rsi, 111 rdi`
- `addl %esi,%edi` = `01 f7`：`f7` = `11 110 111`，`edi ← edi + esi`
- 也可编码为 `03 fe`：编码不唯一
- `/digit`：reg 字段充当操作码延伸（`81 /0` 加、`81 /5` 减、`81 /7` 比较）

## 立即数的长度

| 指令 | 编码 |
|---|---|
| `addl $1, %eax` | `83 c0 01`（imm8 符号扩展） |
| `addl $1000, %ecx` | `81 c1 e8 03 00 00` |
| `addl $1000, %eax` | `05 e8 03 00 00`（`eax` 专用短格式） |
| `movq $-1, %rax` | `48 c7 c0 ff ff ff ff` |
| `movabsq $0x11..88, %rax` | `48 b8` + 8 字节 |

- 小常数（$-128$ 到 $127$）指令更短

## SIB 与特殊编码

- `r/m=100` → 后跟 SIB：`scale | index | base`
- `movl %eax,12(%rbx,%rcx,8)` = `89 44 cb 0c`
    - `44` = `01 000 100`：disp8、`eax`、有 SIB
    - `cb` = `11 001 011`：×8、`rcx`、`rbx`
- `rsp` 作基址必须带 SIB；`rsp` 不能作变址
- `mod=00, r/m=101` → `rip` + disp32（64 位）
    - 所以 `(%rbp)` 要写成 `0(%rbp)`：`48 8b 45 00`

## REX 前缀：0100 W R X B

| 位 | 扩展 |
|---|---|
| W | 64 位操作数 |
| R / X / B | `reg` / `index` / `r/m` 或 `base` 的第 4 位 |

- `movq %r9,(%r12)` = `4d 89 0c 24`
- `r12` 低 3 位是 `100` → 像 `rsp` 要 SIB；`r13` 像 `rbp` 要位移
- 有 REX 时编号 100–111 改指 `spl bpl sil dil`
    - `movb %sil,%bl` = `40 88 f3`；`movb %ah,%sil` 无法编码

## 练习：切分 13 个字节

```
f0 48 81 84 d8 44 33 22 11 78 56 34 12
```

1. `f0`：`lock` 前缀
2. `48`：REX.W
3. `81`：指令组，后跟 ModR/M 和 imm32
4. `84` = `10 000 100`：disp32、`/0` 即 add、有 SIB
5. `d8` = `11 011 000`：×8、`rbx`、`rax`
6. 位移 `0x11223344`，立即数 `0x12345678`

→ `lock addq $0x12345678, 0x11223344(%rax,%rbx,8)`

## VEX 与 EVEX

- SSE：`0f 58` + 必需前缀区分 `addps`/`addpd`(`66`)/`addss`(`f3`)/`addsd`(`f2`)
- VEX（`c4`/`c5`）：压缩 REX 位、转义、前缀，新增 `vvvv` = 第三操作数
- `vaddsd %xmm2,%xmm1,%xmm0` = `c5 f3 58 c2`
- 位取反存放：32 位模式下次字节高两位必为 `11`，像不可能的 `les`/`lds`
- EVEX（`62`，原 `bound`）：4 字节，32 个向量寄存器 + 掩码

## 变长编码的代价

- 译码难并行：要先知道上一条的长度
    - 长度预译码、缓存标记边界、微操作缓存
- 同一串字节多种读法：

```c
void setv(unsigned *p) { *p = 0x90c35f58u; }
/* c7 07 58 5f c3 90 | c3
   从第 3 字节读：popq %rax; popq %rdi; ret */
```

- ROP 攻击正是搜集这种 gadget（见“安全与可靠性”章）
- 反汇编只能是近似的

## x86 浮点的三代

| 代 | 寄存器 | 现状 |
|---|---|---|
| x87（1980，8087） | 8 × 80 位，栈式 | IA32 默认；x86-64 仅 `long double` |
| SSE/SSE2（1999/2000） | 16 × 128 位 `%xmm` | x86-64 标量浮点标准 |
| AVX（2011 起） | `%ymm`/`%zmm` | 三操作数，向量为主 |

- 助记符：`ss` 标量单、`sd` 标量双；`ps`/`pd` 打包（SIMD，另见向量小节）

## SSE 标量：调用约定与例子

- 参数 `%xmm0`–`%xmm7`；返回 `%xmm0`；**全部调用者保存**
- 可变参数函数：`%al` = 用到的向量寄存器数

```
# double poly(x, a, b, c) = (a*x + b)*x + c
    mulsd   %xmm0, %xmm1     # a*x
    addsd   %xmm2, %xmm1     # + b
    mulsd   %xmm0, %xmm1     # * x
    addsd   %xmm3, %xmm1     # + c
    movapd  %xmm1, %xmm0     # 送回返回寄存器
    ret
# -mavx：最后一条 vaddsd %xmm3,%xmm1,%xmm0，省掉 movapd
```

## 常用标量指令

| 类别 | 指令 |
|---|---|
| 传送 | `movsd` 内存↔寄存器；`movapd` 寄存器间 |
| 算术 | `addsd subsd mulsd divsd sqrtsd minsd maxsd` |
| 转换 | `cvtsi2sdl/q`、`cvttsd2si`（截断）、`cvtss2sd` |
| 比较 | `ucomisd`、`comisd` |
| 位运算 | `andpd xorpd pxor` |

- 无浮点立即数：常数放只读区，`mulsd .LC1(%rip), %xmm0`
- `pxor %xmm0,%xmm0` 得 $+0.0$
- 转换前多一条 `pxor`：切断“只写低位”带来的虚假依赖

## 比较：ucomisd 与 PF

| 结果 | ZF | PF | CF |
|---|---|---|---|
| $a > b$ | 0 | 0 | 0 |
| $a < b$ | 0 | 0 | 1 |
| $a = b$ | 1 | 0 | 0 |
| 无序（NaN） | 1 | 1 | 1 |

- 复用无符号跳转 `ja jb`
- `a == b`：`setnp` 且 ZF = 1，两步
- `a < b`：改写为 `comisd` + `seta`（$b > a$），NaN 自动为假
- `comisd` 对安静 NaN 报异常，`ucomisd` 不报

## AVX 编码的标量语义

- `vaddsd`：低 64 位为结果，64–127 位抄自源 1，128 位以上清零
- 传统 SSE `addsd`：128 位以上不动
- 混用两种编码 → 部分处理器有状态转换代价
- 编译器在 AVX 代码后插 `vzeroupper`

## x87：浮点寄存器栈

- 8 个 80 位寄存器（1 + 15 + 64 位，显式整数位）
- 状态字中 3 位 TOP；`%st(0)` 是栈顶
- `fld` 压栈，带 `p` 的弹栈；后缀 `s l t` = 单/双/扩展
- `fldz`、`flds`、`fmuls`、`faddp`、`fxch`、`fstpl`、`fucomip`
- 还有 `fsin fcos fptan fpatan fyl2x`

## x87 点积（gcc -m32）

```
    fldz                        # s = 0
.L5:
    flds   (%eax)               # 压入 x[i]
    fmuls  (%edx)               # st0 = x[i]*y[i]
    faddp  %st, %st(1)          # s += st0，弹栈
    addl   $4, %eax
    addl   $4, %edx
    cmpl   %ecx, %eax           # 到 &x[n] 了吗
    jne    .L5
    ret                         # 结果在 st(0)
```

- 栈深在 1 和 2 之间往复，累加和始终在栈底

## x87 为什么被淘汰

- 栈式寄存器难做寄存器分配，满屏 `fxch`
- 每条指令隐式读写 TOP，难以乱序执行
- 默认 80 位中间精度
    - 结果依赖是否溢出到内存，优化级别会改变结果
    - 双重舍入
    - IA32 上 `FLT_EVAL_METHOD` = 2
- SSE 按操作数精度计算，结果确定

## 协处理器的来历

- 8087 是独立芯片；x87 运算指令首字节 `d8`–`df`（ESC）
    - `fldl 4(%esp)` = `dd 44 24 04`；同步用 `fwait`
- 80486DX 起集成，但 CR0 中保留管理位
    - EM = 1：浮点指令触发“设备不可用”，交软件仿真
    - TS = 1：任务切换后首次浮点指令触发异常 → 懒惰保存浮点状态
- Linux 0.11 的“仿真”只发 `SIGFPE`
- 细节见“特权架构与异常”与“操作系统”章

## IA32：8 个寄存器的世界

- 无 `q` 指令；`leal`；`push`/`call` 每次 4 字节
- 64 位整数用 `%edx:%eax`
    - `(long long)a*b` → `movl 4(%esp),%eax; imull 8(%esp)`
    - `a/b` → `cltd; idivl 8(%esp)`
- 无 `rip` 相对寻址：PIC 靠 `call` 取 PC

```
__x86.get_pc_thunk.ax:
    movl (%esp), %eax
    ret
```

## IA32 与 x86-64 调用约定

| | IA32 | x86-64 |
|---|---|---|
| 整数参数 | 全压栈，第 1 个在最低地址 | `rdi rsi rdx rcx r8 r9` |
| 返回值 | `eax`、`edx:eax`、`st(0)` | `rax`、`xmm0` |
| 调用者保存 | `eax ecx edx` | `rax rcx rdx rsi rdi r8–r11` |
| 被调用者保存 | `ebx esi edi ebp` | `rbx rbp r12–r15` |
| 返回结构体 | 隐藏指针，`ret $4` 弹掉 | 小的用寄存器 |

- cdecl/stdcall/fastcall 对比见“程序的机器级表示”

## 经典 IA32：有帧指针

```
weigh:                     # int weigh(a, b, int *out)
    pushl  %ebp
    movl   %esp, %ebp
    movl   8(%ebp), %eax       # a
    leal   (%eax,%eax,2), %eax # 3a
    addl   12(%ebp), %eax      # + b
    movl   16(%ebp), %edx      # out
    movl   %eax, (%edx)
    subl   $1, %eax
    popl   %ebp
    ret
```

- 参数在 `%ebp` 正偏移 $+8, +12, +16$；局部变量在负偏移
- `(%ebp)` 存上一帧 `%ebp`，`4(%ebp)` 是返回地址 → 可回溯

## 调用方与栈对齐

```
caller:                    # int caller(int x)
    pushl  %ebp
    movl   %esp, %ebp
    subl   $28, %esp           # 局部变量 + 对齐填充
    leal   -12(%ebp), %eax     # &t
    pushl  %eax                # 参数从右往左压
    pushl  $10
    pushl  8(%ebp)             # x
    call   weigh
    addl   -12(%ebp), %eax     # r + t
    leave
    ret
```

- 入口 `%esp` 模 16 余 12 → 压 ebp 余 8 → 减 28 余 12 → 压 12 字节 → `call` 时对齐

## 现代 IA32：省略帧指针

```
caller:
    subl   $16, %esp       # x 在 20(%esp)
    leal   12(%esp), %eax  # &t
    pushl  %eax            # x 移到 24
    pushl  $10             # x 移到 28
    pushl  28(%esp)        # 压入 x
    call   weigh
    addl   24(%esp), %eax  # t 现在在 24
    addl   $28, %esp
    ret
```

- 指令更少，`%ebp` 可作普通寄存器
- 同一变量偏移随 `%esp` 变化，读代码要逐条跟踪
- 仅栈帧大小可变（VLA、`alloca`）时必须用帧指针

## 对比 x86-64

```
caller:
    subq   $16, %rsp
    leaq   12(%rsp), %rdx      # 第 3 参数
    movl   $10, %esi           # 第 2 参数
    call   weigh               # x 原样留在 %edi
    addl   12(%rsp), %eax
    addq   $16, %rsp
    ret
```

- IA32：每个参数一写一读内存 + 寄存器不够导致溢出
- 栈上参数紧邻返回地址 → 32 位缓冲区溢出实验的舞台

## MIPS 与 LC-3 汇编编程

## MIPS 汇编要点

- 寄存器约定：`$zero`、`$v0–1` 返回、`$a0–3` 参数、`$t0–9` 临时、`$s0–7` 保存、`$sp $fp $ra`、`$at` 留给汇编器
- 只有寄存器比较分支 `beq bne` + `slt`；`blt li la move` 是伪指令
- 套路同 RISC-V：条件取反跳过；往回跳的循环；`sll` 算下标偏移
- 调用：`jal` 写 `$ra`，`jr $ra` 返回
- 历史设计：分支延迟槽；乘除结果在 `hi`/`lo`
- MARS/SPIM 用 `syscall` 提供 I/O；异常寄存器 EPC、Cause 见“特权架构与异常”

## LC-3 汇编要点

- 16 位，8 个寄存器，按字寻址；运算只有 `ADD AND NOT`
- 访存：`LD/ST`（PC 相对）、`LDI/STI`（间接）、`LDR/STR`（基址）、`LEA`
- `BR` 看 N/Z/P；`JSR`/`JSRR` 存返回地址到 `R7`，`RET`
- 伪操作：`.ORIG .FILL .BLKW .STRINGZ .END`
- 结构化编程：顺序、条件、循环三种结构逐层分解

| `TRAP` | `x20` | `x21` | `x22` | `x23` | `x25` |
|---|---|---|---|---|---|
| 服务 | GETC | OUT | PUTS | IN | HALT |

## Y86-64 与 Hack 机器语言

## Y86-64：裁剪过的 x86-64

- 15 个寄存器（无 `%r15`），条件码 ZF/SF/OF，状态码 AOK/HLT/ADR/INS
- `mov` 拆成 `irmovq rrmovq mrmovq rmmovq`；只有基址 + 位移寻址
- `OPq`（add/sub/and/xor）只在寄存器间；`jXX cmovXX call ret pushq popq halt nop`
- 编码：首字节 = 指令码 + 功能码；寄存器字节；8 字节常数
    - 长度只有 1、2、9、10 字节
- Arch Lab：`yas`/`yis` 写链表求和（迭代、递归）与块复制；再给处理器加 `iaddq`

## Hack：最小可用的机器语言

- 状态：A、D 两个 16 位寄存器，M = 内存[A]；指令与数据内存分开
- A 指令 `@value`：最高位 0，装入 15 位常数
- C 指令 `dest=comp;jump`：`111` + comp(7) + dest(3) + jump(3)
- A 身兼数据、数据地址、跳转地址 → 一条指令不要既访问 M 又跳转
- 汇编器：标签 `(LOOP)`、变量从 16 起分配、`R0–R15`、`SCREEN` 16384、`KBD` 24576
- 先写伪代码再翻译；数组 = 地址放进 A 再读写 M
- 无停机指令：结尾放无限循环

## 小结

- x86 的寄存器名族、变长编码、两套浮点都是兼容性的历史沉积
- 编码：前缀 → REX/VEX → 操作码 → ModR/M → SIB → 位移 → 立即数
- x86-64 标量浮点走 SSE：`%xmm0–7` 传参，全调用者保存，NaN 靠 PF
- x87 栈式 80 位，只剩 IA32 和 `long double`
- IA32：参数全在栈上，帧指针可有可无
- MIPS、LC-3、Y86-64、Hack：越简单，越能看清指令集的本质
