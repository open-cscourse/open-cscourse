# 块与线程层中间表示与后端代码生成

## 本节逻辑脉络与核心问题

<!-- 大纲 张量化与片上专用存储域下降 -->

![](fig/roadmap.svg){width=74%}

调度后的标量循环仍无法直驱二维矩阵单元与显式片上缓存。本节依次剖析张量化下降、块与线程方言优化遍、联合划分与库分派，最后界定通用编译覆盖边界并衔接 7.4。

## 内层循环子树匹配与硬件矩阵原语张量化

![](fig/tensorize_match.svg){width=76%}

编译器通过分块将最内层三重循环切分为匹配硬件原语的微块（如 $16 \times 16 \times 16$），经语法树同构核验后替换为单条矩阵指令，并显式分配片上存储域、自动注入异步搬运与同步屏障。

## 张量化四项结构核验与原语替换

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

张量化匹配器依次核验微块尺寸、仿射乘加归约模式、片上存储作用域及物理行步长对齐倍数，任一条件失配即安全拦截改写，防止生成非法对齐指令。

## 块与线程层方言下降及延迟隐藏优化遍

<!-- 大纲 块与线程层方言下降与延迟隐藏 -->

![](fig/ir_lowering_passes.svg){width=74%}

编译后端沿高层块级方言 TTIR、设备线程布局方言 TTGIR、LLVM IR 逐级下降至 PTX 或 AMDGCN，其间依次完成连续对齐宽向量化推导、多级加载前置预取以及物理寄存器与占用率折中。

## 向量化对齐格推导与预取寄存器占用率权衡

::: {.并排 left=50%}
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
:::

抽象解释证明连续与 16 字节对齐后合并为 128 位宽加载；加深预取会抬高单线程存活寄存器并压缩活跃线程束占用率，须严守零溢出底线。

## 算子集收编、前反向联合划分与厂商库分派

<!-- 大纲 算子集收编、联合划分与库分派 -->

![](fig/inductor_offload.svg){width=76%}

算子集收编将两千余种复合算子化归为约 250 个核心原语；前反向联合图通过最小割令重算昂贵的矩阵乘跨割保存、令轻量逐元素值并入反向重算，最后按形状择优生成代码或调用厂商库。

## 自动融合代码生成与厂商算子库的定量择优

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

大归约维 $K$ 下算力占主导，分派高利用率厂商库（如 cuBLAS / CANN）更快；小 $K$ 或重尾声下中间结果读写显存占主导，编译器寄存器内全融合代码生成胜出。

## 通用编译覆盖边界与向算子核函数层的演进

<!-- 大纲 通用编译覆盖边界与核函数演进 -->

![](fig/compiler_boundary.svg){width=74%}

通用编译器擅长自动融合海量逐元素与常规归约子图；而在跨块在线重排注意力、子字节量化微布局、分页键值缓存间接寻址与动态混合专家路由上，需封装为自定义原语并交由 7.4 专用核函数攻坚。
