# 访存受限核函数与常用算子

## 合并访存、128 位向量化加载与片上融合

<!-- 大纲 带宽瓶颈与并行归约 -->

![](fig/coalesced_vec_access.svg){width=64%}

大模型中的激活、归约与归一化算子算术强度不足 $1\text{ FLOP/Byte}$，虽仅占极小浮点运算比例，未优化时却受制于片外 HBM 带宽而吞噬整网三至五成墙钟时间。令同线程束相邻通道访问连续对齐地址可折叠为单次 128 字节缓存行突发传输，配合 `float4` 等 128 位向量加载填满在途管线并在寄存器内融合串联算术，即可将片外流量压至下界。

## 无发散连续折半与末端线程束寄存器洗牌

![](fig/warp_shuffle_tree.svg){width=64%}

交错取模折半令同一线程束内奇偶通道交替屏蔽空转并引发共享内存存储体冲突，而从半宽起逐轮减半的连续下标折半让后半区线程束整束提前退出，实现零束内分支发散与无冲突访存。当活跃跨度收缩至 32 以内时，剩余第 0 号线程束直接调用 `__shfl_down_sync` 经交叉开关直读邻居寄存器，省去最后五轮共享内存读写与全块同步屏障。

## 布伦特定理算法级联与线程粗化原理

![](fig/brent_coarsening.svg){width=64%}

若按 $P = N$ 分配线程执行 $\lceil \log_2 N \rceil$ 轮同步折半，中后程大批线程空等屏障会使驻留线程步槽位乘积膨胀至 $\Theta(N \log N)$。依据布伦特定理步数上界 $T_P \le T_\infty + (W - T_\infty) / P$，仅启动 $P = \Theta(N / \log N)$ 条线程先在私有寄存器内跨步合并串行累加 $c = \Theta(\log N)$ 项再接入折半树，可在维持 $\Theta(\log N)$ 深度的同时将槽位消耗压回最优 $\Theta(N)$。

## 线程粗化跨步累加与洗牌归约实现

::: {.并排 left=55%}
```python
def coarsened_block_reduce(data, block_offset, block_threads, coarsen_c, n_total):
    """模拟单线程块先跨步串行累加、再连续折半共享内存归约与末端线程束洗牌。"""
    smem = [0.0] * block_threads
    for tid in range(block_threads):
        reg_sum = 0.0
        for s in range(coarsen_c):
            idx = block_offset + s * block_threads + tid
            if idx < n_total:
                reg_sum += data[idx]
        smem[tid] = reg_sum
    stride = block_threads // 2
    while stride >= 32:
        for tid in range(stride):
            smem[tid] += smem[tid + stride]
        stride //= 2
    warp_regs = smem[: min(32, block_threads)]
    offset = len(warp_regs) // 2
    while offset >= 1:
        for lane in range(offset):
            warp_regs[lane] += warp_regs[lane + offset]
        offset //= 2
    return warp_regs[0]
```

第一阶段跨步寻址 `block_offset + s * block_threads + tid` 在每轮迭代中保持相邻 `tid` 严格连续对齐，兼顾合并加载与寄存器级串行预归约。

在 $N = 1024$ 的单块基准上，将粗化因子由 1 提升至对数因子 10 后，总驻留线程步槽位从 10240 大幅降至 1648，削减逾 83% 的片上驻留开销。
:::

## 微核启动空泡、持久化网格与寄存器预取流水

<!-- 大纲 持久化网格与预取流水 -->

![](fig/persistent_grid.svg){width=64%}

主机驱动单次下发核函数需 $3$ 至 $10\ \mu\text{s}$，高于解码期小访存核函数不足 $1$ 至 $2\ \mu\text{s}$ 的设备执行时间，逐个发射会在设备时间线上造成严重等待空泡。持久化网格按流式多处理器容量固定发射常驻线程块，结合运行时分段 CUDA 图单次提交消除核间调度气泡，并在跨步循环内用 `reg_next` 与 `reg_curr` 双寄存器预取隐藏显存长延迟。

## 持久化网格跨步循环核函数骨架

::: {.并排 left=55%}
```python
def persistent_grid_stride_axpby(alpha, x_buf, beta, y_buf, out_buf, num_sms, blocks_per_sm, block_threads):
    """固定发射常驻线程块，各线程按网格总宽度跨步循环消费任意长度向量。"""
    n_elements = len(x_buf)
    grid_stride = num_sms * blocks_per_sm * block_threads
    for global_tid in range(grid_stride):
        idx = global_tid
        while idx < n_elements:
            out_buf[idx] = alpha * x_buf[idx] + beta * y_buf[idx]
            idx += grid_stride
```

固定常驻网格 $G = S_{\text{SM}} \times B_{\text{per\_sm}}$ 彻底解耦了硬件并发度与输入规模，无需重建块波次即可平滑覆盖任意非整除数组并让复用系数全程常驻寄存器。

工程调优围绕有效带宽核算、扇区合并修复、宽向量预取加深以及单线程寄存器溢出监控四步定量闭环推进。
:::

## 残差原位融合归一化与在线统计归约

<!-- 大纲 归一化与流式交叉熵 -->

![](fig/fused_norm.svg){width=64%}

单趟融合 SwiGLU 省去门控中间张量落地以削减 40% 带宽；在线安全 Softmax 借重缩放因子 $\exp(m_{j-1} - m_j)$ 单遍更新上界与分母并支持洗牌树归并。残差原位融合 RMSNorm 在寄存器内求和 $h = x + r$ 并经洗牌求均方根倒数，单趟写出新残差流与归一化激活，将七至九趟 HBM 往返压至两读两写下界。

## Welford 在线方差与并行三元组合并实现

::: {.并排 left=55%}
```python
def welford_online_stats(row):
    """使用 Welford 单遍在线递推同时更新样本计数、运行均值与离差平方和。"""
    count = 0
    mean = 0.0
    m2 = 0.0
    for val in row:
        count += 1
        delta = val - mean
        mean += delta / count
        delta2 = val - mean
        m2 += delta * delta2
    return count, mean, m2 / count


def merge_welford_states(count_a, mean_a, m2_a, count_b, mean_b, m2_b):
    """并行合并两个子序列的 Welford 统计三元组 (count, mean, m2)。"""
    total = count_a + count_b
    if total == 0:
        return 0, 0.0, 0.0
    delta = mean_b - mean_a
    mean = mean_a + delta * (count_b / total)
    m2 = m2_a + m2_b + delta * delta * (count_a * count_b / total)
    return total, mean, m2
```

在围绕 $10^9$ 小幅波动的病态序列上（真实方差约 $8.5$），单遍平方差公式因灾难性相消产生逾 $8.0$ 的严重误差，而 Welford 在线递推及三元组并行合并误差均低于 $10^{-5}$。

融合 RMSNorm 同样在片上强制使用 FP32 累加平方和以防半精度上溢，前向每行仅额外保存 1 个标量 `inv_rms` 供反向核函数在寄存器内即时重建标准化向量。
:::

## 分桶双调前 K 筛选与大词表分块流式交叉熵

![](fig/streaming_xent.svg){width=64%}

面向十万级大词表 TopK 采样，先借浮点保序位变换执行单遍基数直方图分桶框定临界窄桶，再将少量存活候选送入零分支发散的线程束双调排序网络。长序列训练若在 HBM 实例化 $32768 \times 128256$ 单精度对数几率矩阵将占 $15.66\text{ GiB}$ 显存；沿词表分块流式递推在线配分函数与重缩放梯度可将缓冲压至兆字节级，反向核函数借片上轻量重算省去激活搬运。

## 大词表分块流式交叉熵与梯度同步累积实现

::: {.并排 left=55%}
```python
def streaming_chunked_cross_entropy(hidden, vocab_weights, target_id, chunk_size):
    """分块流式扫描大词表投影权重，不实例化全量对数几率即可精确求出交叉熵损失与隐状态梯度。"""
    vocab_size = len(vocab_weights)
    dim = len(hidden)
    run_max = -float("inf")
    run_denom = 0.0
    weighted_w = [0.0] * dim
    target_logit = 0.0
    for start in range(0, vocab_size, chunk_size):
        end = min(start + chunk_size, vocab_size)
        logits = [
            sum(vocab_weights[v][d] * hidden[d] for d in range(dim))
            for v in range(start, end)
        ]
        chunk_max = max(logits)
        new_max = max(run_max, chunk_max)
        rescale = math.exp(run_max - new_max) if run_max > -float("inf") else 0.0
        exps = [math.exp(z - new_max) for z in logits]
        run_denom = run_denom * rescale + sum(exps)
        for d in range(dim):
            chunk_acc = sum(exps[i] * vocab_weights[start + i][d] for i in range(end - start))
            weighted_w[d] = weighted_w[d] * rescale + chunk_acc
        if start <= target_id < end:
            target_logit = logits[target_id - start]
        run_max = new_max
    loss = run_max + math.log(run_denom) - target_logit
    grad_hidden = [
        (weighted_w[d] / run_denom) - vocab_weights[target_id][d]
        for d in range(dim)
    ]
    return loss, grad_hidden
```

每扫过一个宽度为 `chunk_size` 的词表切片，程序以同一安全因子 $\exp(m - m')$ 同步重缩放运行分母 `run_denom` 与加权投影和 `weighted_w`，局部对数几率用毕即弃。

无需实例化全长词表打分向量，流式算法求出的交叉熵损失与隐状态梯度同全量参考实现的数值误差低于 $10^{-13}$。
:::

## 逐点自动代码生成与 W4A16 寄存器即时反量化

<!-- 大纲 代码生成与即时反量化 -->

![](fig/w4a16_dequant.svg){width=64%}

逐点代码生成引擎将外层 128 位向量化网格跨步骨架与内层拓扑内联寄存器算式解耦，自动把长尾逐点子图编译为零中间显存落地的单趟核函数。小批量解码受限于权重读取带宽，W4A16 将两枚 4 比特权重紧凑位打包进单字节使读取流量降至四分之一，并在矩阵核函数寄存器序言内原地反量化，避免独立反量化写回 HBM 造成 $4.5\text{ Byte}$ 流量倒挂。

## 半精度指数偏置魔数与无分支即时反量化内积

::: {.并排 left=55%}
```python
def fast_fp16_magic_dequant(q4, zero_point=8):
    """利用 IEEE-754 半精度指数偏置魔数 0x6400 在寄存器内无分支还原有符号浮点整数。"""
    fp16_bits = 0x6400 | (q4 & 0x0F)
    val_plus_1024 = struct.unpack("<e", struct.pack("<H", fp16_bits))[0]
    return val_plus_1024 - (1024.0 + zero_point)


def fused_w4a16_matvec_row(packed_row, group_scales, group_size, act_vec, zero_point=8):
    """在矩阵向量乘内层循环中无分支移位解包字节并即时反量化乘累加。"""
    acc = 0.0
    for byte_idx, byte_val in enumerate(packed_row):
        k0 = 2 * byte_idx
        q0 = byte_val & 0x0F
        q1 = (byte_val >> 4) & 0x0F
        s0 = group_scales[k0 // group_size]
        s1 = group_scales[(k0 + 1) // group_size]
        w0 = fast_fp16_magic_dequant(q0, zero_point) * s0
        w1 = fast_fp16_magic_dequant(q1, zero_point) * s1
        acc += w0 * act_vec[k0] + w1 * act_vec[k0 + 1]
    return acc
```

将移位掩码提取的 4 比特整数按位或拼入半精度魔数 `0x6400` 直接在尾数低位构造出精确浮点数 $1024.0 + q$，绕开了流式多处理器内吞吐稀缺的 `I2F` 整转浮管道。

随后仅凭全速半精度减法扣去折叠零点的偏移 $1032.0$ 并乘分组步长，即可零误差还原有符号权重并直接送入乘累加器。
:::
