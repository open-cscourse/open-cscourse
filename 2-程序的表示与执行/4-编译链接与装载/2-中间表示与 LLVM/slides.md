# 中间表示与 LLVM

## 从直译耦合到多层中间表示漏斗

<!-- 大纲 多层中间表示与控制流图 -->

![](fig/ir_funnel.svg){width=84%}

引入与语言和硬件解耦的虚拟指令集后，$M$ 门语言配 $N$ 种架构的适配模块从 $M \times N$ 降至 $M + N$。高层贴近语法树做语义重构，中层摊平控制流承载通用优化，低层逼近物理指令完成寄存器分配与调度。

## 三地址码摊平嵌套表达式与控制结构

::: {.并排 left=50%}
![](fig/tac_cfg.svg){width=96%}

```c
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
```
:::

三地址码限制每条指令最多两源一目，把嵌套循环与分支拆为原子四元组。示例函数线性化为 18 条指令，切成 7 个基本块与 8 条跳转边。

## 首指令切分与同名变量覆写困境

```python
    bmap = {b.label: b for b in blocks}
    for b in blocks:
        term = b.instrs[-1]
        if term.op == "br":
            b.succs = [term.args[0]]
        elif term.op == "br_cond":
            b.succs = [term.args[1], term.args[2]]
        for s in b.succs:
            bmap[s].preds.append(b.label)
```

按跳转目标与分支后继切分首指令，每个基本块保持单入口单出口并以终结指令收尾。累加器 `acc` 在 3 个基本块中被反复覆写又在 3 处被读取，带环路径上的使用与定义交织成网，迫使每次分析反复迭代全图位向量。

## 静态单赋值与汇合点 φ 函数

<!-- 大纲 静态单赋值与支配边界 -->

![](fig/ssa_dom_phi.svg){width=74%}

静态单赋值规定程序文本中每个变量名仅赋值一次，变量名直接等同于产生它的唯一定义指令，使用到定义链退化为单个指针。汇合处通过块首虚拟指令 $\phi$ 按实际前驱入边选择对应版本，并在寄存器分配前消解为拷贝。

## 沿支配树回溯求解支配边界

::: {.并排 left=48%}
![](fig/ssa_dom_phi.svg){width=96%}

```python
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
:::

支配边界是某块定义刚失去独占统治权的交界块，也是唯一需插 $\phi$ 的位置。累加器经两轮迭代插两条 `phi`，循环变量仅在循环头插一条 `phi`。

## LLVM 库化架构与分阶段工具链

<!-- 大纲 LLVM 架构与遍优化流水线 -->

```bash
clang -E -c sum_step.c -o sum_step.i
clang -O0 -Xclang -disable-O0-optnone -S -emit-llvm sum_step.c -o sum_step_mem.ll
opt -S -passes='mem2reg' sum_step_mem.ll -o sum_step_ssa.ll
opt -S -passes='sccp,dce' sum_step_ssa.ll -o sum_step_opt.ll
llc sum_step_opt.ll -o sum_step.s
clang -ccc-print-phases sum_step.c
```

LLVM 以形式化中间表示为唯一交换契约，将前端、优化器与后端拆为可独立链接的程序库，支撑起 Rust、Swift、Julia 与 XLA 等生态。可读文本 `.ll`、二进制位码 `.bc` 与内存 C++ 对象树完全同构，可逐阶段拆解检验。

## 四级嵌套容器与双向值引用链

![](fig/llvm_hierarchy.svg){width=74%}

中间表示按 `Module`、`Function`、`BasicBlock` 与 `Instruction` 四级容器嵌套，每个基本块强制以终结指令收尾。底层通过 `Value`、`User` 与 `Use` 显式维护双向链表，常数时间即可定位唯一定义点或遍历全部使用者。

## 前端栈槽形态与 mem2reg 寄存器提升

![](fig/mem2reg_lift.svg){width=76%}

静态单赋值约束仅针对虚拟寄存器而不限制栈内存，前端在 `-O0` 下统一将局部变量生成为 `alloca` 栈帧槽位与 `load`/`store` 读写。中端首遍运行 `mem2reg` 即可将未逃逸栈槽提升为带 `phi` 的虚拟寄存器，静态指令从 44 条降至 19 条。

## 提升后的寄存器级静态单赋值代码

::: {.并排 left=48%}
![](fig/mem2reg_lift.svg){width=96%}

```llvm
loop_cond:
  %acc.1 = phi i32 [ 0, %entry ], [ %acc.4, %if_merge ]
  %i.1 = phi i32 [ 0, %entry ], [ %i.2, %if_merge ]
  %cmp0 = icmp slt i32 %i.1, %n
  br i1 %cmp0, label %loop_body, label %loop_end

loop_body:
  %cmp1 = icmp slt i32 %i.1, 4
  br i1 %cmp1, label %then_blk, label %else_blk
```
:::

提升后的代码显式携带位宽类型，由 `icmp` 配合 `br` 表达循环与分支。参数取 10 时动态执行从 182 步降至 120 步，87 次栈访存全部清零。

## 引用链上的常量传播与级联死代码消除

::: {.并排 left=48%}
![](fig/ssa_const_dce.svg){width=96%}

```python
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
```
:::

常量传播顺着引用链填入编译期常量，真分支累加直接变为立即数加 10。死代码消除按零引用计数反向级联剪枝，全函数收敛至 15 条指令。

## 遍管理器、分析缓存失效与编排次序

![](fig/pass_manager.svg){width=84%}

分析遍只读提取结构信息并由 `AnalysisManager` 缓存，转换遍改写代码后返回 `PreservedAnalyses` 以复用未受影响的支配树、定向作废已过期的引用链。系统化的全局与循环优化及机器码后端将在 2.4.3 节展开。
