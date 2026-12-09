# 中间表示与 LLVM

## 本小节位置

- 小节 1 已给出三段式与 $m + n$ 的理由，IR 只是一个接口名字
- 本小节补 IR 的内容本身：三地址码与 SSA、LLVM 架构、IR 结构、Pass
- 优化算法与后端代码生成：小节 3
- 计算图层面的 IR：「AI编译器」各节

## 什么是中间表示

- 广义：编译过程中任何中间节点的表示
- 狭义：编译器明确定义的数据结构 + 书写它的语言
- 好用的说法：**编译器自己定义、面向编译场景的 ISA**
- 状态机视角下的中间代码生成：
    - 源程序变量 → IR 变量（`%1`、`%2`……）
    - 源程序语句 → IR 指令（`alloca`、`store`、`load`、`add`、`call`、`ret`）
- 要求只有一条：翻译前后行为等价
- clang 用 LLVM IR，gcc 用 GIMPLE

## 多层 IR 与三地址码

- **HIR**：贴近源语言；AST + 符号表算一种（IDE、Java/Go 的高层优化）
- **MIR**：与语言、硬件都无关；三地址码是代表（传播、死代码、代数化简）
- **LIR**：与机器指令近乎一一对应；架构相关优化与代码生成
- 三地址码：每条指令最多两源一目 = 四元组 `(op, 操作数1, 操作数2, 结果)`
- 七类即可覆盖：赋值、二元算术、一元运算、条件/无条件跳转、调用、返回
- 优点：简单、清晰、优化潜力大、机器独立
- 同一思路：NEMU 的 RTL 基本指令 → 通向二进制翻译（QEMU）

## 静态单赋值（SSA）

- 问题：变量反复覆盖，`x = 1; x = x + 1;` 之后的 `x` 来自哪一行？
- 规则：每个变量在程序文本中**有且只有一个赋值点**
- 做法：多次赋值的变量拆成带版本号的 $x_1, x_2, x_3$
- 质变：变量名 ≡ 产生它的那条唯一指令
    - use-def 链退化成一个指针；定义点直接挂 def-use 列表
- 红利：常量沿链传播；使用链为空即死代码，并反向连锁消除
- 存疑：课件把非 SSA 估为 $O(N^2)$、SSA 为 $O(N)$，只是量级直观

## φ 函数

- 汇合点难题：`if` 产生 $x_1$、`else` 产生 $x_2$，之后用哪个？
- 在汇合块块首插入虚拟指令 $x_3 = \varphi(x_1, x_2)$
- 语义：按控制流实际从哪条前驱边进来选源值（多路选择器）
- 插在哪里？算**支配边界**（dominance frontier），再对新 φ 重复到不动点
- φ 不是机器指令：寄存器分配前消解成前驱块末尾的拷贝
- 交叉引用：「AI编译器／数据流分析基础与代数简化」

## LLVM 架构：组件独立与库化

- GCC 与 LLVM 的逐项对比、苹果的来龙去脉：见小节 1
- LLVM 不是一个可执行程序，而是一组可单独链接的程序库
- 前端只管产出 IR，后端只管对接寄存器/指令/调度
    - 加一门语言或一个架构，不必改动另一侧
- 前提：IR 是前端、优化器、后端之间**唯一**的交换数据结构
- IR 的三个取向：
    - 更独立（可被编译器之外的分析器、插桩工具重用）
    - 更正式（明确规范 + C++ API）
    - 更接近硬件（类 RISC 强类型，调用惯例抽象为 `call`/`ret`）

## 名字与生态

- 2000 年起于伊利诺伊大学（Vikram Adve、Chris Lattner）
- 原为 Low Level Virtual Machine 缩写，范围超出虚拟机后弃用
- 今天只是品牌：LLVM IR、Clang、lld、LLDB、libc++、MLIR……
- 许可证：9.0.0 起由 BSD 改为带 LLVM 附加条款的 Apache 2.0
- 建立在 LLVM 上：Julia（JIT）、XLA → JAX、TVM、Rust、Swift、Modular
- Chris Lattner：「编译器的黄金时代」

## 工具链实践

```shell
clang -E -c hello.c -o hello.i          # 预处理
clang -emit-llvm hello.i -c -o hello.bc # bitcode
clang -S -emit-llvm hello.c -o hello.ll # 可读文本 IR
opt -passes='instcount,adce' -stats -o out.bc hello.bc
llc hello.ll -o hello.s                 # IR → 目标汇编
clang hello.s -o hello                  # 汇编 + 链接
clang -ccc-print-phases hello.c         # 查看阶段树
```

- `-S` 管「停在汇编层」，`-emit-llvm` 管「汇编语言是 IR」
- 阶段树：`input` → `preprocessor` → `compiler`(ir) → `backend`(assembler)
    → `assembler`(object) → `linker`(image) → `bind-arch`
- 这里的 `backend` 就是「IR → 汇编文本」，不是「后端优化」

## LLVM IR 的三种等价形式与语法

- 形式：内存中的 C++ 对象 / 二进制 bitcode `.bc` / 文本 `.ll`，完全等价
- `;` 注释；`@` 全局符号；`%` 局部值与基本块标签
- `define` 定义函数，`declare` 只给原型；类型显式：`i32`、`align 4`
- `alloca` 栈槽，`store`/`load` 读写，`add`/`mul`/`srem` 运算，`ret` 返回
- `icmp eq/slt …` → `i1`；`br i1 %c, label %a, label %b` / `br label %c`
- 于是 `if`/`while`/`for` 都只是「跳转 + 分支」
    - 循环常呈现为 `while.cond` / `while.body` / `while.end`
- 地址计算统一交给 `getelementptr`

## 为什么 `-O0` 的 IR 里看不到 φ

- `-O0` 下每个局部变量都是一个 `alloca` 槽，读写全走 `load`/`store`
- 内存不受 SSA 约束——SSA 规则只管虚拟寄存器
- `mem2reg`（以及更一般的 `SROA`）这一遍才让函数进入 SSA：
    - 把地址未逃逸的栈槽提升为 SSA 虚拟寄存器
    - 在需要的汇合点补上 φ
- 之后全局值编号、循环不变量外提等优化才有工作对象

## IR 在内存中的结构

- 几乎一切皆 `Value`；`User` 使用 `Value`；`Use` 是一次具体引用
    - use-def 链与 def-use 链由此被显式维护，分析可直接遍历
- `Module`：翻译单元，`datalayout`、`target triple`、元数据
- `Function`：签名、参数、基本块列表、属性（`isDeclaration()`、`arg_begin()`）
- `BasicBlock`：一串指令，必须以终结指令结尾（`getTerminator()`）
- `Instruction`：运算原子（`getOpcode()`、`op_begin()`、`isTerminator()`）
- 存疑：有资料称「内存模型基于基本块、每块有自己的内存空间」，不成立
    - IR 里内存只能经指针 `load`/`store`；`alloca` 分的是栈帧槽位

## Pass 是什么

- 对 IR 的一次完整扫描或处理，只做一件相对独立的事（`LoopUnroll`）
- **分析 Pass**：只读，存下高层信息并提供查询接口
    - 必须提供 `invalidate`：别人改了 IR，结果可能失效
    - 例：基础别名分析、标量演化、支配树
- **转换 Pass**：读分析结果并改写指令或控制流
    - 例：内联、死代码消除、全局值编号
- **工具 Pass**：只做功能性的事，如抽出基本块供 bugpoint 用

## Pass 的依赖、粒度与运行

- 显式依赖：「我需要某项分析」，PassManager 自动排在前面
- 隐式依赖：「我要求 IR 已是某种形态」（已 mem2reg、循环已简化）
    - 无法自动推导，必须人工排好顺序
- 粒度：`ModulePass`（限制最少）、`FunctionPass`（最常用），另有循环、CGSCC
- 过时说法：`BasicBlockPass` 已被移除
- 新 PassManager：实现 `run(IR 单元&, AnalysisManager&)`，返回 `PreservedAnalyses`
- `-O1`/`-O2`/`-Os` 就是预置流水线（见小节 3）；`opt -passes='...'` 手工指定
- 来源错误：`adce` 是转换 Pass；「合并重复全局常量」的 Pass 名是 `constmerge`
- 图级 Pass：见「AI编译器／图级优化的基本 Pass」
