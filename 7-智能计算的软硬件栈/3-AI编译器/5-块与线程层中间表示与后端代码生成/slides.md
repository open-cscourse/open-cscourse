# 块与线程层中间表示与后端代码生成

## 内层微块子树匹配与硬件矩阵原语张量化
<!-- 大纲 张量化与片上专用存储域下降 -->

![](fig/tensorize_ast_match.svg){width=64%}

分块调度将最内层三重循环切分为匹配硬件矩阵单元的固定微块（如 $16 \times 16 \times 16$），为跨越一维向量化限制奠定结构基础。编译器后端在抽象语法树上完成四项同构核验后，将包含 4096 次标量乘加的内层循环子树一次性替换为单条硬件矩阵原语调用。

## 张量化四项结构核验与原语替换计划

::: {.并排 left=55%}
```python
def match_and_tensorize(loop_desc, spec):
    """校验最内层三重循环子树是否满足硬件矩阵原语规约并生成张量化改写计划。"""
    if loop_desc["inner_tile"] != spec["tile"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "tile_mismatch"}
    if loop_desc["reduce_op"] != "fma" or not loop_desc["affine_axes"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "pattern_mismatch"}
    if loop_desc["scope"] != spec["scope"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "scope_mismatch"}
    if (loop_desc["stride_a"] % spec["align"] != 0) or (loop_desc["stride_b"] % spec["align"] != 0):
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "unaligned_stride"}
    tm, tn, tk = spec["tile"]
    M, N, K = loop_desc["problem_size"]
    calls = (M // tm) * (N // tn) * (K // tk)
    return {"matched": True, "intrinsic": spec["name"], "num_calls": calls, "reason": "ok"}
```

匹配器依次核验微块三维跨度、线性仿射下标与乘加归约语义、片上物理存储作用域以及行步长 8 元素对齐约束。在 $64 \times 48 \times 32$ 矩阵乘上，合规程序可将 98304 次标量乘加压缩为 24 次硬件矩阵原语调用，任何未对齐步长或片外作用域均被静态拦截。
:::

## 显式片上存储域分配与异步搬运屏障注入

![](fig/dma_barrier_pipeline.svg){width=64%}

后端存储改写遍在软件显式寻址的共享内存或达芬奇 L0A、L0B、L0C 缓冲区内静态分配物理偏移，并按生命周期复用无重叠分块空间。访存下降遍将片外到片上的循环拷贝映射为 `cp.async`、TMA 或 MTE 异步指令，并依据跨迭代读写依赖自动注入 `wait_group`、`bar.sync` 或 `wait_flag` 同步屏障。

## 块级方言到线程布局方言与目标指令的四级下降
<!-- 大纲 块与线程层方言下降与延迟隐藏 -->

![](fig/ttir_ttgir_lowering.svg){width=64%}

编译后端沿块级方言 TTIR、设备线程布局方言 TTGIR、通用底层表示 LLVM IR 逐级下降至 PTX 或 AMDGCN 目标指令。TTGIR 在张量静态类型上显式挂载线程束分布式布局编码，自动消去兼容算子间的冗余转换，并通过逻辑行列按位异或混洗消除 32 路共享内存存储体冲突。

## 整除与连续性静态格推导宽向量访存

::: {.并排 left=55%}
```python
def infer_vector_width(base_offset, row_stride, inner_stride, block_cols, max_vec=8):
    """基于指针基址对齐度、行步长对齐度与内轴连续性静态推导最大合法向量化宽度。"""
    if inner_stride != 1:
        return 1
    base_align = greatest_pow2_divisor(base_offset, max_vec)
    stride_align = greatest_pow2_divisor(row_stride, max_vec)
    tile_align = greatest_pow2_divisor(block_cols, max_vec)
    return min(max_vec, base_align, stride_align, tile_align)
```

前向数据流抽象解释沿指针算术追踪最大二次幂整除因子与内轴连续步长。当基址偏移、矩阵行步长与分块列宽均整除 8 且内轴步长为 1 时，编译器将 8 次半精度读取合并为单条 128 位 `ld.global.v4.b32` 宽向量加载，失配时自动安全降级为 4 或 1。
:::

## 多级软件加载前置预取与寄存器占用率折中

![](fig/prefetch_occupancy_tradeoff.svg){width=64%}

软件流水遍在片上共享内存开辟 $S$ 槽环形缓冲区，于序言阶段提前发出前 $S - 1$ 步异步加载，并在稳态主循环中将第 $t$ 步矩阵计算与第 $t + S - 1$ 步后台预取重叠以隐藏 300 至 500 周期的显存延迟。加深预取级数会抬高单线程并发保活寄存器数量，进而压缩流式多处理器可并发驻留的线程束占用率。

## 预取流水深度与单线程物理寄存器上限核算

::: {.并排 left=55%}
```python
def estimate_warp_occupancy(base_regs, regs_per_stage, num_stages,
                            sm_total_regs=65536, warp_size=32, max_warps=64, max_thread_regs=255):
    """估算多级加载前置预取下的单线程存活寄存器数、溢出量与流式多处理器占用率。"""
    live_regs = base_regs + regs_per_stage * num_stages
    spilled_regs = max(0, live_regs - max_thread_regs)
    alloc_regs = min(live_regs, max_thread_regs)
    warps_by_reg = sm_total_regs // (alloc_regs * warp_size)
    active_warps = max(1, min(max_warps, warps_by_reg))
    return {
        "live_regs": live_regs,
        "spilled_regs": spilled_regs,
        "active_warps": active_warps,
        "occupancy": round(active_warps / max_warps, 4),
    }
```

在基础开销 64 寄存器、每级新增 32 寄存器的账本下，预取从 $S = 2$ 增至 $S = 4$ 会令单线程存活寄存器从 128 升至 192，活跃线程束占用率由 25.0% 降至 15.6%。一旦增至 $S = 7$，存活需求达 288 并突破单线程 255 寄存器上限，导致 33 个寄存器溢出至慢速局部显存。
:::

## 算子集收编与前反向联合计算图最小割划分
<!-- 大纲 算子集收编、联合划分与库分派 -->

![](fig/decomp_mincut_partition.svg){width=64%}

算子集收编遍将逾 2000 种高层框架复合算子递归拆解为约 250 个闭合核心原语（如 Core ATen 或 StableHLO），大幅收敛多芯片后端适配与融合规则复杂度。训练期 AOTAutograd 在前反向联合计算图上求解最大流最小割，令重算高昂的矩阵乘输出跨割落盘保存，令轻量逐元素激活并入反向融合核函数原地重算。

## 复合归一化与激活向闭合核心原语集化归

::: {.并排 left=55%}
```python
def decompose_graph(high_level_nodes):
    """将包含复合激活与归一化的高层算子序列收编改写为核心基础原语图。"""
    prim_nodes = []
    for node in high_level_nodes:
        op, name, args = node["op"], node["name"], node["args"]
        if op in CORE_PRIMITIVES:
            prim_nodes.append(dict(node))
        elif op == "silu":
            x = args[0]
            prim_nodes.extend([
                {"op": "neg", "name": f"{name}_neg", "args": [x]},
                {"op": "exp", "name": f"{name}_exp", "args": [f"{name}_neg"]},
                {"op": "const", "name": f"{name}_one", "args": [], "val": 1.0},
                {"op": "add", "name": f"{name}_den", "args": [f"{name}_one", f"{name}_exp"]},
                {"op": "div", "name": name, "args": [x, f"{name}_den"]},
            ])
        elif op == "rms_norm":
            x, eps = args[0], node.get("eps", 1e-5)
            prim_nodes.extend([
                {"op": "mean_sq", "name": f"{name}_msq", "args": [x]},
                {"op": "const", "name": f"{name}_eps", "args": [], "val": eps},
                {"op": "add", "name": f"{name}_var", "args": [f"{name}_msq", f"{name}_eps"]},
                {"op": "rsqrt", "name": f"{name}_inv", "args": [f"{name}_var"]},
                {"op": "mul", "name": name, "args": [x, f"{name}_inv"]},
            ])
        else:
            raise ValueError(f"Unsupported composite op {op}")
    return prim_nodes
```

串联的 RMSNorm 与 SiLU 经数学定义递归展开为 `mean_sq`、`rsqrt`、`exp` 与逐元素四则运算共 11 个核心原语节点。后端循环融合器无需针对特定复合算子定制模板，仅靠通用“归约接逐元素内联”规则即可生成单遍显存读写的融合核函数。
:::

## 厂商算子库分派与编译器全融合生成的临界反转

![](fig/hybrid_dispatch_crossover.svg){width=64%}

面对带自定义复合尾声的矩阵乘法，分派 cuBLAS 或 CANN 等厂商算子库具备更高的微架构算力利用率，但需付出中间 $M \times N$ 结果写回并重读显存及二次启动开销。编译器块级全融合生成虽在矩阵乘主体效率略低，却能在片上寄存器内原地消化全部尾声，两者随归约维 $K$ 变化呈现胜出反转。

## 混合后端执行路径的定量择优模型

::: {.并排 left=55%}
```python
def select_execution_backend(M, N, K, elem_bytes=2, peak_tflops=312.0, bw_gbps=2000.0,
                             lib_eff=0.85, codegen_eff=0.68, launch_us=5.0):
    """对比厂商库加独立尾声核函数与编译器全融合代码生成两套方案的端到端延迟。"""
    flops = 2.0 * M * N * K
    base_bytes = (M * K + K * N + M * N) * elem_bytes
    t_lib_gemm = max(flops / (peak_tflops * lib_eff * 1e6), base_bytes / (bw_gbps * 1e3))
    t_epilogue = (2.0 * M * N * elem_bytes) / (bw_gbps * 1e3)
    total_lib_us = t_lib_gemm + t_epilogue + 2.0 * launch_us
    t_cg_fused = max(flops / (peak_tflops * codegen_eff * 1e6), base_bytes / (bw_gbps * 1e3))
    total_cg_us = t_cg_fused + 1.0 * launch_us
    choice = "library_plus_epilogue" if total_lib_us <= total_cg_us else "fused_codegen"
    return {"choice": choice, "library_us": round(total_lib_us, 2), "fused_codegen_us": round(total_cg_us, 2)}
```

在大归约维 $M = N = K = 4096$ 下，浮点算力耗时占主导，分派厂商算子库以 561.8 微秒优于全融合生成的 652.81 微秒。在窄归约维 $M = N = 4096, K = 64$ 下，中间张量显存往返成为主要瓶颈，编译器全融合代码生成将总延迟从 60.86 微秒压低至 22.3 微秒。
:::

## 通用图编译器的覆盖边界与核函数协同架构
<!-- 大纲 通用编译覆盖边界与核函数演进 -->

![](fig/compiler_kernel_boundary.svg){width=64%}

通用图编译器擅长全自动融合迭代空间规整对齐的逐元素激活长链、旋转位置编码、常规层归一化及反向激活重算子图。针对分块注意力在线重排与线程束分工、低比特量化寄存器位解包、分页键值缓存动态页表寻址以及混合专家动态路由四类瓶颈，现代系统将其精调核函数注册为自定义原语，交由 7.4 专用核函数层攻克。
