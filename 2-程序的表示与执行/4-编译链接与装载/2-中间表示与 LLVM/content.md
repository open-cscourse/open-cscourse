# 中间表示与 LLVM

在 2.4.1 节末尾，我们用 793 行 C 语言搭起了一个直接将源程序翻译为 x86-64 汇编的编译器，输出虽与系统编译器逐字节一致，两道结构性瓶颈却暴露无遗。第一道瓶颈是多语言与多硬件的组合爆炸：要让 C、Rust、Swift、Julia 等 $M$ 门语言运行在 x86-64、Arm64、RISC-V 与图形处理器等 $N$ 种指令集架构（instruction set architecture，简称 ISA）之上，直译方案必须开发并维护 $M \times N$ 套后端，仅 4 门语言配 4 种架构就要写 16 套代码生成器。第二道瓶颈是树状结构的局部视野：抽象语法树（abstract syntax tree，简称 AST）按语法嵌套组织节点，遍历子树时既难以跨语句识别编译期常量链，也无法追踪局部变量在分支与循环中被反复覆写后的真实流向。现代编译器化解这两道难题的支点，是在前端语法树与后端机器码之间插入一层与源语言和具体硬件均解耦的中间表示（intermediate representation，简称 IR）。

## 语法树直译的瓶颈与多层中间表示

广义上看，源程序在编译流水线中经历的每一种内部形态都可以算作中间表示，词法记号流与抽象语法树皆在此列；狭义上，中间表示专指编译器在中端明确定义的一套形式化数据结构及配套文本语言。理解中间表示最直观的视角，是把它看作一套由编译器自主设计、专门面向程序分析与变换的虚拟指令集。从状态机演化的角度审视，编译的本质是把源语言定义的状态机等价翻译为目标处理器指令集的状态机，而中间代码生成正是横跨两者的一座桥梁：前端将源程序的局部变量与控制语句翻译为中间表示里的虚拟寄存器与基本运算指令，只要保证翻译前后程序的外部可观测行为完全等价，后端就可以彻底忘掉源语言是 C 还是 Rust，专心将这套虚拟指令集映射到物理寄存器与硬件流水线上。

一旦引入这层标准化的虚拟指令集，$M$ 门语言到 $N$ 种架构的网状直译耦合就收敛为漏斗状的三段式管线。前端只需编写 $M$ 个转换模块将各自语言的语法树降级为统一的中间表示，后端只需编写 $N$ 个代码生成器将中间表示翻译为目标机器码，翻译模块总数从 $M \times N$ 降至 $M + N$。更重要的是，常量传播、死代码消除、循环不变量外提等数十项通用优化只需在中间表示上编写一次，就能自动惠及全部 $M$ 门语言与全部 $N$ 种处理器。

![从多对多直译架构到多层中间表示漏斗的解耦演进，四门语言与四种架构所需的适配模块从 16 套收敛为 8 套，且中端优化得以完全复用。](fig/ir_funnel.svg){width=94%}

生产级编译器通常还在内部划分出多层抽象，让不同性质的分析运行在最契合的表示上。高层中间表示（high-level intermediate representation，简称 HIR）紧贴源语言语义，带类型注解的语法树与符号表即属此类，集成开发环境的代码重构、Go 与 Java 的数组越界检查消除常在此完成。中层中间表示（mid-level intermediate representation，简称 MIR）剥离了源语言语法糖与硬件寄存器细节，把嵌套表达式与控制结构摊平为线性指令与控制流图，承担绝大多数机器无关的全局优化，GCC 的 GIMPLE 与本章剖析的 LLVM 中间表示均处于这一核心层。低层中间表示（low-level intermediate representation，简称 LIR）与物理机器指令近乎一一对应，显式暴露寄存器类别与寻址模式，支撑指令选择、寄存器分配与调度。维护多层表示需付出多次逐级下降（lowering）的工程代价，但能让每一遍优化都在恰当的抽象粒度上高效施展。

将复杂操作拆解为少量正交微指令的思想同样见于指令集模拟器与虚拟化系统。南京大学《计算机系统基础》实验中的模拟器 NEMU 定义了一套架构中立的寄存器传输语言（register transfer language，简称 RTL），将复杂的 x86 或 RISC-V 指令拆解为若干条基本微操作，既提升了代码复用率，也直接通向 QEMU 式的动态二进制翻译：先将源架构机器码提升为中立微操作，再由后端翻译成宿主机原生指令流执行。

## 三地址码与基本块控制流图

要让中层中间表示成为优化算法的理想工作台，首先必须消除抽象语法树中任意深度的表达式嵌套与结构化控制语句。最通行的线性化形态是三地址码（three-address code，简称 TAC）[^242-aho-2006]，其核心约束简洁明了：每条指令最多只允许出现三个地址（即两个源操作数与一个目的操作数），每条指令只完成一次原子运算或一次控制转移。在编译器内部，一条三地址码天然对应一个四元组 `(运算符, 源操作数1, 源操作数2, 目的变量)`，无须使用的位置留空即可。对于一门完整的过程式语言，只需定义常数与拷贝赋值、二元算术与逻辑运算、一元运算、无条件跳转、条件跳转、函数调用以及函数返回这 7 类三地址指令，就足以无损表达任意复杂的源程序。

我们以一段兼有编译期常量链条、无用计算、条件分支与循环迭代的 C 函数 `sum_step` 作为贯穿全节的定量实验基准，观察它如何一步步从源代码蜕变为高度精简的中间表示：

```c
int sum_step(int n) {
  int scale = 2 * 3;
  int step = scale + 4;
  int dead = step * 5;
  int dead2 = dead + 1;
  int acc = 0;
  int i = 0;
  while (i < n) {
    if (i < 4) {
      acc = acc + step;
    } else {
      acc = acc + 1;
    }
    i = i + 1;
  }
  return acc;
}
```

在这段代码中，前四行声明了相互依赖的算术表达式，其中前两个变量的值在编译期即可确定，而后两个变量算完之后从未被后续语句读取；随后的循环内嵌了一个条件分支，根据循环变量 $i$ 是否小于 4 决定向累加器 `acc` 加上步长 `step` 还是加上 1。当输入参数 $n$ 取 0、1、3、4、6、10 时，该函数分别返回 0、10、30、40、42、46。前端将这棵语法树摊平为线性三地址码后，原本嵌套的循环与分支结构全部转化为显式的小于比较指令 `lt`、条件跳转 `br_cond` 与无条件跳转 `br`，总计生成 18 条静态三地址指令。

仅有扁平的指令列表还不足以支撑全局优化，因为跳转指令随时可能打断顺序执行流。编译器接下来需要把线性指令流切分为控制流图（control flow graph，简称 CFG）：图中的每个节点是一个基本块（basic block），即一段“单入口、单出口”的最长连续指令序列，控制流只能从基本块的第一条指令进入，顺序执行完内部所有运算后，无一例外地从最后一条终结指令（terminator，包括条件跳转、无条件跳转或函数返回）离开；图中的每条有向边则代表基本块之间潜在的跳转路径。

切分基本块的标准算法通过扫描指令流识别“首指令”（leader）：程序的第一条指令是首指令；任意条件或无条件跳转的目标标签处的第一条指令是首指令；紧跟在跳转或返回指令之后的下一条指令也是首指令。每一条首指令到下一条首指令前夕（或程序末尾）之间的片段，恰好构成一个封闭的基本块。下面的 Python 函数展示了这一切分与建图过程：

```python
def slice_basic_blocks(name: str, params: list[str], stream: list[tuple]) -> Function:
    """按首指令（leader）规则将线性三地址码切分为基本块并连接控制流图。"""
    blocks: list[BasicBlock] = []
    current: BasicBlock | None = None
    for op, dest, args in stream:
        if op == "label":
            current = BasicBlock(label=dest)
            blocks.append(current)
            continue
        if current is None:
            current = BasicBlock(label="entry")
            blocks.append(current)
        current.instrs.append(Instruction(op=op, dest=dest, args=list(args)))
        if op in TERMINATORS:
            current = None

    bmap = {b.label: b for b in blocks}
    for b in blocks:
        term = b.instrs[-1]
        if term.op == "br":
            b.succs = [term.args[0]]
        elif term.op == "br_cond":
            b.succs = [term.args[1], term.args[2]]
        for s in b.succs:
            bmap[s].preds.append(b.label)
    return Function(name=name, params=list(params), blocks=blocks)
```

把 `sum_step` 的 18 条三地址码送入 `slice_basic_blocks` 后，程序被精确切分为 7 个基本块与 8 条有向跳转边：入口块 `entry` 完成初始化后无条件落入循环头块 `loop_cond`；循环头块测试 $i < n$，为假时跳往出口块 `loop_end` 返回累加结果，为真时进入循环体块 `loop_body`；循环体块测试 $i < 4$ 并分叉至真分支块 `then_blk` 与假分支块 `else_blk`；两个分支各自更新累加器后汇合于分支汇合块 `if_merge`，递增 $i$ 并沿一条向上的循环回边跳回循环头块。

![函数 sum_step 的 18 条三地址码按首指令规则切分为 7 个单入口单出口基本块，并由终结指令连接成含 8 条有向边的控制流图。](fig/tac_cfg.svg){width=94%}

在控制流图成型的那一刻，非静态单赋值三地址码的深层缺陷也随之浮出水面。观察累加器变量 `acc`：它在入口块、真分支块与假分支块这 3 个不同基本块中都被赋予了新值，又在真分支块、假分支块与循环出口块这 3 个位置被读取。当编译器站在真分支块的加法指令处追问右边的源操作数究竟来自哪一次赋值时，答案取决于运行时的历史轨迹：第 1 次进入循环时它来自入口块的初值 0；第 2 次进入时可能来自上一轮的真分支块，也可能来自上一轮的假分支块。

编译原理把从变量的一次读取回溯到其所有可能赋值点的关系称为使用到定义链（use-def chain），把从一次赋值指向其所有可能读取点的关系称为定义到使用链（def-use chain）。在允许同名变量反复覆写的三地址码里，$D$ 处定义与 $U$ 处使用在带环控制流图上交织成一张多对多的稠密网，最坏情况下可产生 $D \times U$ 量级的交叉关联。编译器每做一次常量传播或死代码判断，都不得不先在整个控制流图上用位向量反复迭代到达定值（reaching definitions）数据流方程直至收敛到不动点；一旦某条转换遍删改了一处赋值，整张到达定值网又得推倒重算。

## 静态单赋值与支配边界上的汇合函数

既然分析困难的根源在于同名变量被反复覆写，静态单赋值（static single assignment，简称 SSA）形式[^242-cytron-1991]便给出了一条釜底抽薪的铁律：在程序的静态文本中，每一个变量名有且仅有一条赋值指令。原本在多处被赋值的源程序变量，由编译器按定义位置拆分为带独立版本号的新名字，例如把 `acc` 拆成 `%acc.0`、`%acc.1`、`%acc.2` 等互不冲突的虚拟寄存器。

这一约束引发了程序表示的质变。因为全函数内每个名字只被定义一次，变量名本身就等同于产生该值的唯一指令。原本一对多的使用到定义链退化为单个指针，任意操作数都能在 $O(1)$ 时间内直达唯一定义点；每条定义指令也能直接挂载一张定义到使用链表，精准记录全部引用者。许多传统上需要全图迭代位向量的数据流分析，由此简化为顺着定义到使用链走一遍的稀疏遍历：工程文献常将两者的宏观开销直观对比为 $O(N^2)$ 量级向 $O(N)$ 量级的跨越（严格复杂度仍取决于具体分析算法与图拓扑，但链式直达取代全图迭代确实带来了数量级加速）。

拆分版本号在顺序代码里轻而易举，真正的难点出现在控制流汇合处。在示例函数中，真分支块算出了 `%acc.2`，假分支块算出了 `%acc.3`，两者汇合于分支汇合块，随后又与入口块共同汇合到循环头块。为了让汇合块之后的代码继续使用单一名字，静态单赋值在汇合块开头引入了虚拟汇合指令 $\phi$ 函数（文本形式写作 `phi`）：

$$x_{\text{merged}} = \phi([v_1, B_1],\; [v_2, B_2])$$

它相当于受控制流驱动的多路选择器：运行时实际沿哪一个前驱块 $B_k$ 进入当前块，$\phi$ 指令就选出对应的输入版本 $v_k$；同一块首的全部 $\phi$ 指令并发读取入边旧值。硬件并不存在名为 $\phi$ 的物理机器指令，它在后端寄存器分配前夕会被消解为各前驱块末尾的寄存器拷贝。

要在任意控制流图上不重不漏地安放最少数量的 $\phi$ 指令，Cytron 等人在 1991 年借助支配关系（dominance）给出了标准算法[^242-cytron-1991]。若从函数入口块到达基本块 $Y$ 的每条路径都必经基本块 $X$，则称 $X$ 支配 $Y$；所有严格支配 $Y$（支配且不等于 $Y$）的节点中离 $Y$ 最近的唯一节点称为 $Y$ 的直接支配节点（immediate dominator，简称 idom），各节点挂向其直接支配节点即构成支配树（dominator tree）。

若基本块 $X$ 定义了某变量的新版本，在 $X$ 严格支配的子树内所有路径都必先经过 $X$，直接引用绝无歧义。歧义首次出现的位置，恰是控制流刚迈出 $X$ 支配范围的第一步汇合块，称为 $X$ 的支配边界（dominance frontier，简称 DF）：基本块 $Y$ 属于 $X$ 的支配边界，当且仅当 $X$ 支配 $Y$ 的某个前驱块，却不严格支配 $Y$ 本身。直观地说，支配边界正是“$X$ 的定义能够到达、却恰好失去独占权”的交界关卡。利用 Cooper、Harvey 与 Kennedy 的前驱回溯法[^242-cooper-2001]，从每个多前驱块沿支配树回溯至直接支配节点即可算出支配边界：

```python
def compute_dominance_frontier(
    fn: Function, idom: dict[str, str | None]
) -> dict[str, set[str]]:
    """沿前驱回溯至直接支配节点，收集每个基本块的支配边界（DF）。"""
    df: dict[str, set[str]] = {b.label: set() for b in fn.blocks}
    for b in fn.blocks:
        if len(b.preds) >= 2:
            for p in b.preds:
                runner: str | None = p
                while runner is not None and runner != idom[b.label]:
                    df[runner].add(b.label)
                    runner = idom[runner]
    return df
```

插入 $\phi$ 指令本身又在汇合块中制造了一处新的变量定义，这处新定义还可能继续向更外层的支配边界扩散，因此算法使用工作表（worklist）求取迭代支配边界直至不动点。以累加器 `acc` 为例，它的原始赋值分布在入口块、真分支块与假分支块。第 1 轮出队时，真假两个分支块的支配边界均为分支汇合块 `if_merge`（因为三者的直接支配节点同为循环体块），算法于是在分支汇合块开头插入第 1 条汇合指令，并将新产生了累加器定义的分支汇合块推入工作表；第 2 轮出队时，分支汇合块的支配边界是循环头块 `loop_cond`（因为分支汇合块有一条回边指向循环头块，而循环头块的直接支配节点是更上层的入口块），算法自动在循环头块开头补上第 2 条汇合指令；对循环变量 $i$ 而言，由于两个条件分支均未修改 $i$，它的原始定义只在入口块与分支汇合块，算法精准地只在循环头块插入 1 条汇合指令，不在分支汇合块产生任何冗余节点：

```python
    # 1. 在迭代支配边界插入汇合点 phi 指令
    phi_vars_at: dict[str, set[str]] = {b.label: set() for b in fn.blocks}
    for var in sorted(global_vars):
        worklist = list(sorted(def_blocks.get(var, set())))
        while worklist:
            blk = worklist.pop(0)
            for frontier in sorted(df[blk]):
                if var not in phi_vars_at[frontier]:
                    phi_vars_at[frontier].add(var)
                    phi_args = [[p, var] for p in bmap[frontier].preds]
                    pos = sum(1 for x in bmap[frontier].instrs if x.op == "phi")
                    bmap[frontier].instrs.insert(pos, Instruction("phi", var, phi_args))
                    if frontier not in def_blocks.get(var, set()):
                        worklist.append(frontier)
```

完成 $\phi$ 节点定位后，只需从支配树根部出发做一次深度优先遍历，为每个基础变量维护一个版本栈：每遇到一处定义就压入新分配的版本号（如 `%acc.1`、`%acc.2`），每遇到一处使用就替换为当前栈顶版本，并在离开当前支配子树时弹出本块压入的版本。至此，示例函数的 18 条三地址码加上 3 条精准投放的汇合指令，共 21 条指令全部满足静态单赋值性质，且在 $n$ 取 0 至 10 的全部测试输入上与原始 C 程序输出完全一致。

![函数 sum_step 的支配树与支配边界（左）驱动两轮迭代插入 3 条 φ 指令并完成变量版本重命名（右），彻底消除同名覆写。](fig/ssa_dom_phi.svg){width=95%}

## LLVM 架构与四级中间表示模型

掌握了控制流图与静态单赋值的构造原理后，再审视当今工业界最通行的编译器基础设施 LLVM，其中的工程设计便一目了然。该项目于 2000 年在伊利诺伊大学由 Vikram Adve 与 Chris Lattner 发起[^242-lattner-2004]，早期曾代表底层虚拟机（Low Level Virtual Machine）；随着版图扩展为涵盖前端 Clang、链接器 lld、调试器 LLDB、标准库 libc++ 以及多级中间表示框架（Multi-Level Intermediate Representation，简称 MLIR）的完整技术栈，官方早已弃用缩写解释，使 LLVM 成为整个编译生态的品牌名称（许可证自 9.0.0 版起升级为带例外条款的 Apache 2.0）。

LLVM 的决定性架构特征在于“组件独立与库化”。它被构建为一组边界清晰、可按需独立链接的 C++ 程序库，前端、中端优化器与后端之间唯一共享的契约就是形式化的中间表示。这一设计赋予其中间表示三项核心特质：第一是独立可重用性，静态分析器、代码插桩器与即时编译（just-in-time compilation，简称 JIT）引擎均可直接读写它；第二是形式化规范与稳定接口，任何变换都有严格的类型校验器兜底；第三是贴近硬件的类精简指令集（reduced instruction set computer，简称 RISC）强类型抽象，无限量虚拟寄存器配以显式位宽类型（如 `i32`、`i1` 与不透明指针 `ptr`），并将平台调用惯例统一抽象为带类型参数的 `call` 与 `ret`。Rust、Swift、Julia，乃至深度学习编译栈中的谷歌 XLA 与 Apache TVM，都建立在这套底座之上。

在实际开发与调优中，我们可以通过一组命令行工具随时拆开编译黑盒，单独观察并操控每一阶段的产物：

```bash
clang -E -c sum_step.c -o sum_step.i
clang -O0 -Xclang -disable-O0-optnone -S -emit-llvm sum_step.c -o sum_step_mem.ll
opt -S -passes='mem2reg' sum_step_mem.ll -o sum_step_ssa.ll
opt -S -passes='sccp,dce' sum_step_ssa.ll -o sum_step_opt.ll
llc sum_step_opt.ll -o sum_step.s
clang -ccc-print-phases sum_step.c
```

上述命令链清晰展示了 LLVM 中间表示的三种完全等价的同构形态。第一种是驻留在编译器进程内存中的 C++ 对象图，供各遍分析与优化高速读写；第二种是磁盘上的人类可读汇编文本（后缀 `.ll`，由 `-S` 指示停在文本汇编层、配合 `-emit-llvm` 指示输出中间表示而非目标机器汇编）；第三种是紧凑的二进制位码（bitcode，后缀 `.bc`，把 `-S` 换成 `-c` 即可生成，常用于跨模块链接时优化），汇编器 `llvm-as` 与反汇编器 `llvm-dis` 可在两种磁盘文件之间无损互转。注意第二行命令附加了 `-Xclang -disable-O0-optnone` 标志：Clang 在 `-O0` 级别默认会给函数打上禁止优化属性以保证源码级单步调试体验，去掉该标记后，独立优化器驱动 `opt` 就能在原始中间表示上自由运行任意指定的优化序列，最后交由静态后端编译器 `llc` 生成目标架构汇编文件。若运行 `clang -ccc-print-phases` 查看驱动阶段树，会依次看到预处理、编译（产出中间表示）、后端降级（将中间表示翻译为汇编文本）、汇编（产出可重定位目标文件）与链接（产出可执行映像）五个核心阶段。

无论处于三种形态中的哪一种，LLVM 中间表示在逻辑上都严格遵循四级嵌套容器结构。最外层是模块 `Module`，对应一个完整的翻译单元，持有目标平台数据布局、目标三元组、全局变量表与函数表；第二层是函数 `Function`，外部引用以 `declare` 仅声明原型，函数定义则以 `define` 给出返回值类型、`@` 前缀的全局符号名、显式类型参数列表以及一串有序的基本块（其中首块自动成为函数入口）；第三层是基本块 `BasicBlock`，以标签名开头，收纳一串顺序执行的指令，并强制以 `br`、`switch` 或 `ret` 等终结指令收尾；最内层则是运算原子 `Instruction`，所有局部虚拟寄存器与基本块标签一律冠以 `%` 前缀，复合类型的地址偏移计算统一由类型安全的 `getelementptr` 指令承担。

![LLVM 中间表示的三种同构载体（上）、Module 到 Instruction 的四级嵌套容器（左下）与 Value/User/Use 双向引用链（右下）。](fig/llvm_hierarchy.svg){width=95%}

支撑这套四级容器高效运转的底层骨架，是 C++ 类层次中精巧的 `Value`（值基类）、`User`（使用者基类）与 `Use`（引用边）三元双向引用模型。在编译器内存内部，“几乎一切可被别处引用的实体皆为值对象”：一条算出结果的指令是值对象，函数的形式参数是值对象，甚至连作为跳转目标的基本块与作为调用目标的函数自身也是值对象。反过来，任何需要消费一个或多个值作为输入的对象都继承自使用者基类（一条运算指令既是值对象也是使用者对象，因为它的结果供下游消费，它自己又消费上游的结果），而每一次具体的操作数引用都由一个轻量级引用边对象连接。借由这层设计，任意指令可通过操作数数组在常数时间内找到它依赖的每一个上游值（即使用到定义链），任意值对象也可通过自身的引用链表在常数时间内遍历所有消费它的下游指令（即定义到使用链），连“把某条旧指令的结果批量替换成一个编译期常量”都只需调用一次 `replaceAllUsesWith` 即可顺链改完。

初学者第一次用 `-O0` 导出 `.ll` 文件时，往往会困惑于一个反直觉现象：既然这套中间表示号称基于静态单赋值，为什么未优化的代码里连一条汇合指令都看不到，满篇反而是栈分配 `alloca`、内存写入 `store` 与内存读取 `load`。查看示例函数在提升前的栈槽形态 `sum_step_mem.ll` 即可看清真相（完整定义共 44 条指令，此处截取循环判断与真分支片段）：

```llvm
loop_cond:
  %v.i0 = load i32, ptr %i, align 4
  %v.n = load i32, ptr %n.addr, align 4
  %cmp0 = icmp slt i32 %v.i0, %v.n
  br i1 %cmp0, label %loop_body, label %loop_end

loop_body:
  %v.i1 = load i32, ptr %i, align 4
  %cmp1 = icmp slt i32 %v.i1, 4
  br i1 %cmp1, label %then_blk, label %else_blk

then_blk:
  %v.acc0 = load i32, ptr %acc, align 4
  %v.step1 = load i32, ptr %step, align 4
  %add0 = add i32 %v.acc0, %v.step1
  store i32 %add0, ptr %acc, align 4
  br label %if_merge
```

这段文本同样严格遵守了静态单赋值规则：仔细核对左侧被赋值的虚拟寄存器 `%v.i0`、`%cmp0`、`%add0` 等，每一个局部寄存器名字依然只被赋值了一次。奥妙在于，静态单赋值约束只管虚拟寄存器，并不约束栈与堆内存；入口块开头的 `alloca` 指令在当前函数的调用栈帧上开辟了一块 4 字节局部变量槽位（注意该指令分配的是归属整个函数栈帧的槽位，绝非某些资料误传的“每个基本块拥有独立内存空间”），返回的栈槽指针本身从未改变，后续对源语言变量的反复覆写全部被前端转嫁成了对同一栈地址的内存写入与读取。

这正是现代编译器解耦前端与中端的精妙设计。如果要求每门语言的前端在生成中间表示时自己直接产出带汇合指令的寄存器级静态单赋值，那么每门新语言的前端开发者就得各自重写一遍支配树与迭代支配边界算法。允许前端先统一生成朴素的栈槽读写代码，前端的工程负担便大幅减轻；紧接着，中端只需在优化流水线开头运行一遍名为 `mem2reg`（内存提升至寄存器，以及针对结构体拆解的标量替换聚合体，即 scalar replacement of aggregates，简称 SROA）的转换遍，扫描所有地址未发生指针逃逸的局部栈槽，统一调用我们在上一节亲手实现过的支配边界算法插入 `phi` 并重命名，即可一举抹去全部冗余访存。对栈槽版本运行该转换遍后，核心循环立刻蜕变为纯粹的寄存器级静态单赋值形式：

```llvm
loop_cond:
  %acc.1 = phi i32 [ 0, %entry ], [ %acc.4, %if_merge ]
  %i.1 = phi i32 [ 0, %entry ], [ %i.2, %if_merge ]
  %cmp0 = icmp slt i32 %i.1, %n
  br i1 %cmp0, label %loop_body, label %loop_end

loop_body:
  %cmp1 = icmp slt i32 %i.1, 4
  br i1 %cmp1, label %then_blk, label %else_blk

then_blk:
  %acc.2 = add i32 %acc.1, %step.0
  br label %if_merge

else_blk:
  %acc.3 = add i32 %acc.1, 1
  br label %if_merge

if_merge:
  %acc.4 = phi i32 [ %acc.2, %then_blk ], [ %acc.3, %else_blk ]
  %i.2 = add i32 %i.1, 1
  br label %loop_cond
```

定量账本清晰地揭示了栈槽提升的收益：提升前 `sum_step_mem.ll` 共有 44 条静态指令（含 7 条栈分配、10 条写入与 11 条读取），在 $n$ 取 10 时动态执行高达 182 步，其中包含 87 次栈内存读写；提升后的 `sum_step_ssa.ll` 静态指令直接骤降至 19 条，7 个栈槽与全部 87 次动态内存读写被彻底清零，补上的 3 条汇合指令把原本隐藏在内存地址背后的数据流完全摊开在了显式的值引用链上。

![前端直出的栈槽形式与经 mem2reg 提升后的寄存器级静态单赋值对比，44 条静态指令压缩至 19 条，n 取 10 时的 87 次栈访存降至 0 次。](fig/mem2reg_lift.svg){width=95%}

## 分析与转换遍流水线

当函数进入干净的寄存器级静态单赋值形态后，编译器的中端优化便以一串模块化“遍”（Pass）的形式依次展开。每一遍都是对中间表示的一次独立遍历，只专注做好单一职责。按照是否修改程序结构，LLVM 将所有的遍划分为三大类：第一类是分析遍（analysis pass），它以只读方式扫描中间表示，提炼出支配树、基础别名分析（alias analysis）、循环嵌套结构或标量演化（scalar evolution）等高层结构信息并缓存起来，供后续多遍查询；第二类是转换遍（transform pass），它消费分析遍提供的信息并实际增删或改写指令与控制流，前提是严格保持程序语义等价，常见的 `mem2reg`、常量传播、激进死代码消除（aggressive dead code elimination，简称 `adce`，部分二手资料误将其归入分析遍，实为典型的转换遍）、全局重复常量合并（`constmerge`）、全局值编号（global value numbering，简称 GVN）与循环不变量外提（loop-invariant code motion，简称 LICM）均属此类；第三类是工具遍（utility pass），负责控制流图可视化导出、合法性校验或抽出独立基本块供缺陷定位工具 `bugpoint` 缩减复现用例等辅助任务。

为了亲眼见证静态单赋值与双向引用链如何让转换遍的复杂度发生质变，我们在自己的最小静态单赋值中间表示上构建一个由常量传播（constant propagation）与死代码消除（dead code elimination，简称 DCE）串联而成的两遍流水线。在第一遍常量传播中，工作表从所有定义指令出发：一旦发现 `%scale.0 = mul 2, 3` 的操作数全是字面常量，便当场折叠出结果 6，并顺着它的定义到使用链表直接定位到计算步长的下游加法指令，将其改写为 `add 6, 4` 并压回工作表继续折叠出 10；接着顺着步长变量的使用链表，一方面把循环真分支中的累加指令替换为立即数加法 `add %acc.1, 10`，另一方面把两条无用算术链一路折叠为 50 和 51，同时把初值 0 直接填入循环头汇合指令的输入槽位。

紧随其后的第二遍死代码消除，在非静态单赋值的传统中间表示上原本需要反复重算活跃变量（live-variable analysis）数据流不动点；而在静态单赋值表示上，判断一条无副作用的纯计算指令是否为死代码，等价于检查其唯一目标名字的使用计数 `use_cnt` 是否等于 0。更具威力的是反向连锁消除效应：当算法删除使用计数为 0 的末端死指令 `%dead2.0` 时，只需顺手将它引用的上游操作数 `%dead.0` 的使用计数减 1；一旦上游指令的计数也随之归零，便立即将其推入待删工作表，进而在同一轮线性扫描中顺藤摸瓜把整条上游算术链一并连根拔除，每处理一条死指令的分摊时间开销仅为 $O(1)$：

```python
class DeadCodeEliminationPass:
    """利用 SSA 显式使用计数，在常数级单步代价内连锁消除无用指令。"""

    name = "dce"

    def run(self, fn: Function, am: AnalysisManager) -> set[str]:
        def_map, uses_map = am.get_def_use(fn)
        use_cnt = {v: len(u) for v, u in uses_map.items()}
        worklist = [
            v for v, inst in def_map.items()
            if use_cnt.get(v, 0) == 0 and inst.op in PURE_OPS
        ]
        dead_vars: set[str] = set()

        while worklist:
            var = worklist.pop()
            if var in dead_vars or var not in def_map:
                continue
            dead_vars.add(var)
            inst = def_map[var]
            for opnd in inst.operands():
                if isinstance(opnd, str) and opnd in use_cnt:
                    use_cnt[opnd] -= 1
                    if (
                        use_cnt[opnd] == 0
                        and opnd in def_map
                        and def_map[opnd].op in PURE_OPS
                    ):
                        worklist.append(opnd)

        for b in fn.blocks:
            b.instrs = [i for i in b.instrs if i.dest not in dead_vars]
        return {"idom"}  # 基本块拓扑未变，支配树缓存依然有效
```

把示例函数送入这条两遍流水线后，入口块中的 6 条初始化与冗余算术指令被一扫而空，只剩 1 条跳往循环头的无条件分支；全函数的静态指令数从提升后的 21 条（对应 `.ll` 中的 19 条）进一步压缩至 15 条，在 $n$ 取 10 时动态执行步数收敛至 116 步（较栈槽形态的 182 步削减了 36.3%，且彻底消除了全部内存访问）。这种“沿定义到使用链正向折叠传播、再按零引用计数反向连锁剪枝”的机制，对于清理现代 C++ 模板展开或深度学习自动微分生成的成百上千个冗余中间节点尤为犀利。

![在静态单赋值引用链上串联常量传播（左）与零使用计数级联死代码消除（右），入口块 4 条算术指令全部消去，静态指令收敛至 15 条。](fig/ssa_const_dce.svg){width=95%}

当工业级编译器把数十甚至上百个遍编排成 `-O1`、`-O2`、`-Os` 等预置优化流水线时，遍管理器 `PassManager` 与分析管理器 `AnalysisManager` 还必须妥善解决两类依赖与缓存一致性问题。第一类是显式的分析依赖：某个转换遍需要查询支配树或别名分析，现代 LLVM 的新版遍管理器（New PassManager[^242-llvm-langref]）不再沿用早期继承函数遍基类重载虚函数的旧式接口（早年更细粒度的基本块遍基类 `BasicBlockPass` 也早已从代码库中移除），而是统一按模块、调用图强连通分量（call graph strongly connected component，简称 CGSCC）、函数或循环四种作用粒度实现运行接口，在需要某项分析时向分析管理器按需索取并自动缓存。当该转换遍改写完指令退出时，必须返回一个保留分析集合 `PreservedAnalyses`，如实声明哪些底层结构未被破坏：例如前文的常量传播与死代码消除只修改了块内指令与操作数，并未增删任何基本块跳转边，因此返回保留支配树标记，后续紧跟的循环分析便可直接复用缓存好的支配树而免于重算；反之，由于操作数引用已被改写，定义到使用链缓存会被 `invalidate` 接口定向作废，确保下一遍读取到最新状态。

![PassManager 按序调度转换遍，并通过返回值通知 AnalysisManager 保留未受影响的支配树缓存、定向作废已过期的定义使用链。](fig/pass_manager.svg){width=94%}

第二类则是无法由管理器自动推导的隐式形态依赖，即编排顺序（phase ordering）问题：许多高阶优化默认假定输入的中间表示已经处于特定规范形态，例如全局值编号与常量传播假定局部变量已经过栈槽提升变为静态单赋值寄存器，循环向量化假定循环已经过简化遍补齐了唯一前置头块（preheader）与规范回边。一旦人为在未做栈槽提升的原始代码上直接调用常量传播与死代码消除，优化器面对满屏的内存读写指令将寸步难行，连 1 条冗余指令也删不掉。如何把局部、全局与循环级优化按严谨的依赖次序编排成完整的优化体系，以及如何将这份精炼至 15 条指令的静态单赋值中间表示进一步通过指令选择、$\phi$ 消解、图着色寄存器分配与指令调度落地为高效的物理机器码，正是下一小节 2.4.3 要接棒展开的核心议题。

[^242-aho-2006]: Alfred V. Aho, Monica S. Lam, Ravi Sethi, and Jeffrey D. Ullman, *Compilers: Principles, Techniques, and Tools* (2nd Edition), Addison-Wesley, 2006, Chapter 6 (Intermediate-Code Generation) & Chapter 8 (Basic Blocks and Flow Graphs).
[^242-cytron-1991]: Ron Cytron, Jeanne Ferrante, Barry K. Rosen, Mark N. Wegman, and F. Kenneth Zadeck, "Efficiently Computing Static Single Assignment Form and the Control Dependence Graph," *ACM Transactions on Programming Languages and Systems (TOPLAS)*, 13(4): 451–490, 1991.
[^242-cooper-2001]: Keith D. Cooper, Timothy J. Harvey, and Ken Kennedy, "A Simple, Fast Dominance Algorithm," *Software Practice and Experience*, Technical Report TR06-33870, Rice University, 2001.
[^242-lattner-2004]: Chris Lattner and Vikram Adve, "LLVM: A Compilation Framework for Lifelong Program Analysis & Transformation," *Proceedings of the International Symposium on Code Generation and Optimization (CGO)*, pp. 75–86, 2004.
[^242-llvm-langref]: LLVM Project, *LLVM Language Reference Manual* & *Writing an LLVM Pass (New Pass Manager)*, https://llvm.org/docs/LangRef.html.

## 参考来源

| 来源类型 | 课程、文献或手册名称 | 本节核实与采纳的核心内容 |
| --- | --- | --- |
| 奠基论文 | Cytron et al., *TOPLAS* 1991[^242-cytron-1991]；Cooper et al. 2001[^242-cooper-2001] | 静态单赋值定义、逆后序支配树算法、迭代支配边界 $\phi$ 插入与栈式重命名 |
| 论文与手册 | Lattner & Adve, *CGO* 2004[^242-lattner-2004]；*LLVM Language Reference Manual*[^242-llvm-langref] | 库化解耦架构、三种同构形态、四级容器与双向引用链、`mem2reg` 与新版遍管理器 |
| 经典教材 | Aho, Lam, Sethi & Ullman《编译原理》（第 2 版）[^242-aho-2006] | 多层中间表示职责划分、三地址码四元组抽象、首指令切分与控制流图构建 |
| 开源课程 | FlagOS《智能计算系统软硬件基础》课时 20 与国际二期 Module 03 | 变量覆写困境、静态单赋值版本拆分、引用链上的常量传播与级联死代码消除 |
| 高校实验 | 一生一芯讲义“编译与链接”；南京大学《计算机系统基础》实验 PA 2.2 节 | 状态机视角下的虚拟指令集与 $M+N$ 解耦、NEMU 寄存器传输语言与二进制翻译 |
| 教程勘误 | ZOMI《AISystem》第三篇第一章“传统编译器”与第三章“前端优化” | 工具链分阶段实践与遍分类（订正原资料中基本块内存空间、`BasicBlockPass` 及 `adce` 分类讹误） |
