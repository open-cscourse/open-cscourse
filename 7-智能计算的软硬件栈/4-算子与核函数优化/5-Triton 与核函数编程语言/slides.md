# Triton 与核函数编程语言

## 线程级 SIMT 与块级 SPMD 的职责切分
<!-- 大纲 块级执行模型与编译下降 -->

![](fig/block_spmd_mask.svg){width=64%}

- 线程级单指令多线程模型要求开发者显式换算标量线程坐标、编排共享内存无冲突步长并手工插入同步屏障，跨硬件代际迁移成本极高。
- Triton 确立块级单程序多数据模型，每个程序实例直接以多维张量分块为运算原语，并借助布尔掩码拦截非整除尾块的越界读写。
- 块内硬件线程束切分、片上共享内存暂存与线程同步屏障全部移交给编译器后端自动推导生成。

## 边界掩码向量加法与片上融合行级 Softmax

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

每个程序实例按 `pid` 构造整块偏移并用 `mask` 保护尾块；融合行级 Softmax 将越界填充值设为负无穷大单位元，在片上寄存器内一次完成归约，省去多次片外显存往返。

## 二维分块矩阵乘法与编译期常量特化

::: {.并排 left=56%}
```python
def matmul_block_kernel(a_buf, b_buf, c_buf, M, N, K, pid_m, pid_n, BM, BN, BK):
    """计算输出矩阵中坐标为 (pid_m, pid_n)、尺寸为 BM x BN 的单个输出分块。"""
    offs_m = [pid_m * BM + i for i in range(BM)]
    offs_n = [pid_n * BN + j for j in range(BN)]
    acc = [[0.0 for _ in range(BN)] for _ in range(BM)]
    for k0 in range(0, K, BK):
        offs_k = [k0 + p for p in range(BK)]
        a_tile = [
            [a_buf[m * K + k] if (m < M and k < K) else 0.0 for k in offs_k]
            for m in offs_m
        ]
        b_tile = [
            [b_buf[k * N + n] if (k < K and n < N) else 0.0 for n in offs_n]
            for k in offs_k
        ]
        for i in range(BM):
            for j in range(BN):
                acc[i][j] += sum(a_tile[i][p] * b_tile[p][j] for p in range(BK))
    for i, m in enumerate(offs_m):
        for j, n in enumerate(offs_n):
            if m < M and n < N:
                c_buf[m * N + n] = acc[i][j]
```

- 二维启动网格中的实例 `(pid_m, pid_n)` 在寄存器中维护累加块 `acc`，沿归约维 $K$ 分块循环乘加后一次性写回显存。
- 工程核函数常对块坐标做分组重编号，令相邻实例集中访问局部输出区以提高二级缓存命中率。
- 分块尺寸须声明为编译期常量 `tl.constexpr`，以便即时编译器静态分配寄存器、展开定长循环并裁剪死分支。
:::

## 从 TTIR 到 TTGIR 的编译下降与布局流转

![](fig/ttir_ttgir_pipeline.svg){width=64%}

- 高层块级中间表示 TTIR 独立于具体硬件线程数，负责完成静态循环展开、步长连续性分析与首地址对齐识别。
- 设备级布局中间表示 TTGIR 在块张量类型上附加分布式布局编码，依次衔接 `#blocked` 合并加载、`#shared` 片上暂存与 `#mma` 矩阵单元寄存器片段。
- 布局兼容的后继逐元素算子可直接原地沿用 `#mma` 寄存器片段完成计算，消除中途落回共享内存的冗余往返。

## 共享内存异或重排消除 32 路存储体冲突

![](fig/swizzle_bank_conflict.svg){width=64%}

- 朴素行优先存放行步长为 32 的分块时，单条线程束同拍读取第 0 列的不同行会全部挤入第 0 号存储体，迫使硬件串行阻塞 32 拍。
- TTGIR 的 `#shared` 布局将逻辑坐标 `(row, col)` 映射至物理列 `col ^ (row % 32)`，无需额外消耗片上存储空间。
- 异或双射性质保证按行写入与按列读取均一对一均匀散落至 32 个独立存储体，实现单拍零冲突并行访问。

## 共享内存列读取冲突路数的定量核算

::: {.并排 left=55%}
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

- 未开启异或重排时，32 条线程计算的字地址模 32 全部等于 0，最大冲突路数高达 32 路。
- 开启 `use_swizzle=True` 后，第 `row` 行逻辑第 0 列映射至物理第 `row` 列，最大冲突路数即刻降至理想的 1 路。
:::

## 多级软件流水缓冲与单核片上存储边界
<!-- 大纲 自动调优、排错与跨平台移植 -->

![](fig/sram_pipeline_stages.svg){width=64%}

- 多级软件流水按 `num_stages` 在共享内存中开辟环形缓冲槽，令显存异步预取与矩阵计算重叠执行以隐藏长访存延迟。
- 片上共享内存字节需求满足 $S_{\text{SRAM}} = \text{num\_stages} \times (B_M B_K + B_K B_N) \times \text{elem\_bytes}$，超出单核物理上限的配置必须在调优前剔除。
- 即时编译按类型、16 字节对齐与常量拼装缓存键，线上变长推理须对动态序列长度分桶取整以防频繁触发重测速。

## 自动调优候选过滤与吞吐评分实现

::: {.并排 left=56%}
```python
def filter_and_score_configs(M, N, K, candidates, sram_limit_bytes=98304, elem_bytes=2):
    """过滤超出硬件片上共享内存上限的非法分块配置，并估算有效吞吐评分。"""
    valid = []
    for cfg in candidates:
        bm, bn, bk = cfg["BM"], cfg["BN"], cfg["BK"]
        stages = cfg["num_stages"]
        sram_need = stages * (bm * bk + bk * bn) * elem_bytes
        if sram_need > sram_limit_bytes:
            continue
        tiles_m = math.ceil(M / bm)
        tiles_n = math.ceil(N / bn)
        fill_ratio = (M * N) / (tiles_m * bm * tiles_n * bn)
        arithmetic_intensity = (2.0 * bm * bn * bk) / ((bm * bk + bk * bn) * elem_bytes)
        pipeline_gain = 1.0 + 0.12 * min(stages - 1, 3)
        score = arithmetic_intensity * fill_ratio * pipeline_gain
        valid.append((round(score, 3), sram_need, cfg))
    valid.sort(key=lambda item: item[0], reverse=True)
    return valid
```

- 在 96 KiB 单核上限与半精度条件下，$256 \times 256 \times 64$ 四级流水需 256 KiB 片上空间，在过滤阶段即被直接淘汰。
- $128 \times 128 \times 32$ 三级流水恰好占用 48 KiB，兼顾高算术强度、网格填充效率与单核多实例并发驻留。
:::

## 四级分层排错阶梯与跨加速器移植要点

![](fig/debug_ladder.svg){width=64%}

- 并发核函数排错由浅入深推进，前端静态断言零开销拦截非法常量，主机解释模式单步核查偏移与掩码下标。
- 设备端复杂融合算子先用一级语句统计摘要锁定异常首现语句，再仅对该窄区间开启二级通道转储，最后以质数边角形状与有限差分核验梯度。
- 跨异构加速器移植须动态查询目标芯片片上容量、执行束宽度、矩阵单元原生精度及连续 DMA 搬运对齐约束。

## 块操作式语言核心抽象与三类生态定位
<!-- 大纲 块操作语言抽象与生态对比 -->

![](fig/tile_lang_spectrum.svg){width=64%}

- 块操作式语言建立在分层存储作用域与子字节打包类型、分片复制偏移异或组合布局代数，以及块级一致控制流集体同步约束之上。
- 逐元素差异选择须采用掩码或三元选择原语 `tl.where` 表达，防止块内线程分支发散引发隐式同步屏障死锁。
- 全自动 Triton 高效覆盖编译器融合与长尾原型，显式块语言 TileLang 精细掌控复杂多缓冲流水，底层指令语言坐镇超高频基础算子库。

## 智能体核函数生成的独占隔离测评闭环
<!-- 大纲 智能体辅助与大模型生成核函数 -->

![](fig/agent_eval_loop.svg){width=64%}

- 单轮大模型生成极易遭遇片上超限或静默越界，实用系统均依托领域知识库检索与真机剖析反馈构建多轮进化搜索闭环。
- 独占隔离测评服务器通过子进程沙箱与超时熔断隔离非法访存崩溃，并借单卡独占租约锁、锁频与缓存冲刷消除并发计时噪声。
- 编译报错行、首个超差元素坐标及寄存器溢出或带宽瓶颈被提炼为结构化诊断摘要，驱动岛屿或树搜索持续演进。

## 反作弊双重审查与公开基准联合评价指标

::: {.并排 left=56%}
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

- 静态防线解析抽象语法树拦截违规调用现成算子库与全局缓存，动态防线以随机显存地址和质数非整除形状排查缓存投机与漏写掩码。
- KernelBench 等公开基准采用联合指标 $\text{fast}_p$，同时考核全测试集数值正确率与超越基线 $p$ 倍的真实加速比例，达标后经语法树拆解自动入库。
:::
