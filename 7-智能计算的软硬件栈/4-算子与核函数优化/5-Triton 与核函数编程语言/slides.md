# Triton 与核函数编程语言

## 本节逻辑脉络与核心问题

<!-- 大纲 块级执行模型与编译下降 -->

![](fig/roadmap.svg){width=74%}

手写线程级核函数跨平台成本高昂，高层框架逐算子下发又受困于显存往返。本节依次剖析块级执行与编译下降、自动调优与分层排错、块语言生态对比以及智能体闭环核函数生成。

## 线程级 SIMT 与块级 SPMD 的职责切分

![](fig/block_model.svg){width=76%}

线程级编程要求开发者显式操控标量线程坐标、共享内存排布与同步屏障；Triton 确立块级单程序多数据模型，以多维小张量块为原语，将块内线程束切分、片上暂存与屏障同步移交给编译器自动推导。

## 块级寻址掩码与片上融合归约核函数

::: {.并排 left=50%}
```python
def vector_add_block_kernel(x_buf, y_buf, out_buf, n_elements, block_size, pid):
    """单个块级程序实例执行一段长度为 block_size 的带掩码向量加法。"""
    block_start = pid * block_size
    offsets = [block_start + i for i in arange(0, block_size)]
    mask = [idx < n_elements for idx in offsets]
    x_tile = block_load(x_buf, offsets, mask, other=0.0)
    y_tile = block_load(y_buf, offsets, mask, other=0.0)
    out_tile = [a + b for a, b in zip(x_tile, y_tile)]
    block_store(out_buf, offsets, out_tile, mask)
```

```python
def fused_row_softmax_kernel(x_buf, out_buf, n_cols, block_size, row_pid):
    """单个程序实例在片上一次完成整行加载、最大值平移、指数归约与写回。"""
    row_base = row_pid * n_cols
    col_offs = arange(0, block_size)
    mask = [c < n_cols for c in col_offs]
    global_offs = [row_base + c for c in col_offs]
    row = block_load(x_buf, global_offs, mask, other=-float("inf"))
    row_max = max(row)
    exps = [math.exp(v - row_max) if m else 0.0 for v, m in zip(row, mask)]
    denom = sum(exps)
    probs = [e / denom for e in exps]
    block_store(out_buf, global_offs, probs, mask)
```
:::

每个程序实例按 `pid` 构造整块偏移并用 `mask` 保护非整除尾块；融合行 Softmax 将越界填充设为 `-inf` 并在片上一次完成归约，省去多次片外显存读写。

## 从 TTIR 到 TTGIR 的布局映射与矩阵指令生成

![](fig/ttir_ttgir.svg){width=76%}

编译器先在高层 TTIR 完成与硬件线程无关的块级优化，再下降至 TTGIR 附加 `#blocked` 合并访存、`#shared` 异或无冲突暂存与 `#mma` 矩阵单元片段等布局属性，并消除兼容算子间的冗余共享内存往返。

## 共享内存异或重排消除存储体冲突

```python
def shared_bank_conflicts(num_lanes, row_stride, use_swizzle=False, num_banks=32):
    """统计单条线程束按列读取二维共享内存第 0 列时落入同一存储体的最大冲突路数。"""
    bank_hits = {}
    for lane in range(num_lanes):
        row = lane
        # 开启异或交错重排后，第 row 行的逻辑第 0 列映射到物理列 (0 ^ (row % num_banks))
        col = (0 ^ (row % num_banks)) if use_swizzle else 0
        word_addr = row * row_stride + col
        bank = word_addr % num_banks
        bank_hits[bank] = bank_hits.get(bank, 0) + 1
    return max(bank_hits.values())
```

朴素行优先排布下，单条线程束按列读取行步长为 `32` 的共享内存分块会全部落入第 `0` 号存储体造成 `32` 路串行冲突；TTGIR 的 `#shared` 布局施加异或重排 `col ^ (row % 32)` 后，无需额外空间即可降至 `1` 路无冲突访问。

## 自动调优资源约束与四级分层排错阶梯

<!-- 大纲 自动调优、排错与跨平台移植 -->

![](fig/autotune_pipeline.svg){width=75%}

自动调优须先按片上容量硬边界 $S_{\text{SRAM}} = \text{num\_stages} \times (B_M B_K + B_K B_N) \times \text{elem\_bytes}$ 剔除超限分块，再实测平衡复用率、并发度与预取深度；并发核函数排错则遵循从静态断言到多形状梯度核验的四级阶梯。

## 块操作语言核心抽象与三类生态定位对比

<!-- 大纲 块操作语言抽象与生态对比 -->

![](fig/lang_spectrum.svg){width=75%}

块操作式语言建立在分层存储作用域、组合布局（分片、复制、偏移、异或重排）与块级一致控制流集体同步之上；全自动 Triton、显式层次化 TileLang 与底层指令级语言在现代算子栈中分层互补。

## 智能体与大模型核函数生成的隔离测评闭环

<!-- 大纲 智能体辅助与大模型生成核函数 -->

![](fig/agent_loop.svg){width=78%}

单轮生成核函数极易遭遇越界、超限或性能退化；有效框架依托子进程沙箱与物理加速卡租约独占的测评服务器消除崩溃污染与并发测速噪声，把报错与剖析瓶颈结构化回传以驱动多轮进化搜索。

## 反作弊核验防线与公开基准联合指标

```python
def evaluate_generated_kernel(candidate_fn, ref_fn, test_inputs, baseline_ms, cand_ms,
                              uses_forbidden_call=False, speedup_p=1.0, tol=1e-5):
    """校验候选核函数是否不含违规调用、在多组形状上数值精确，并判定是否达标 fast_p。"""
    if uses_forbidden_call:
        return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "forbidden_call"}
    for inp in test_inputs:
        out_cand = candidate_fn(inp)
        out_ref = ref_fn(inp)
        if len(out_cand) != len(out_ref):
            return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "shape_mismatch"}
        for u, v in zip(out_cand, out_ref):
            if math.isnan(u) or abs(u - v) > tol:
                return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "value_error"}
    speedup = baseline_ms / cand_ms
    return {"correct": True, "speedup": round(speedup, 3), "fast_p": speedup > speedup_p, "reason": "ok"}
```

审查器先解析语法树静态拦截违规调用现成算子库，再以随机地址与非整除形状动态拦截缓存复用和漏写掩码投机，最后按 $\text{fast}_p$ 联合指标判定是否入库。
