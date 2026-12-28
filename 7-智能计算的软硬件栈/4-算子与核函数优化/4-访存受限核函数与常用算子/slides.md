# 访存受限核函数与常用算子

## 本节逻辑脉络与核心问题

<!-- 大纲 带宽瓶颈与并行归约演进 -->

![](fig/roadmap.svg){width=74%}

低算术强度算子受困于片外显存带宽与微秒级启动开销。本节依次剖析合并访存与并行归约演进、持久化网格与预取流水、高频归一化与流式交叉熵，以及逐点代码生成与子字节即时反量化。

## 并行树形归约演进与线程束寄存器洗牌

![](fig/tree_reduction.svg){width=74%}

连续下标折半使后半线程束整束提前退休，消除了取模折半的分支发散与存储体冲突；活跃跨度降至 `32` 以内时切换为线程束寄存器洗牌原语，省去末端五拍共享内存读写与块级同步屏障。

## 布伦特定理与算法级联线程粗化开销核算

```python
def brent_reduction_metrics(n_elements, coarsen_factor):
    """核算线程粗化归约的并发线程数、串行加并行总步数及线程步乘积开销。"""
    num_threads = math.ceil(n_elements / coarsen_factor)
    serial_steps = coarsen_factor - 1
    tree_steps = math.ceil(math.log2(num_threads)) if num_threads > 1 else 0
    total_steps = serial_steps + tree_steps
    thread_step_slots = num_threads * total_steps
    return {
        "num_threads": num_threads,
        "total_steps": total_steps,
        "thread_step_slots": thread_step_slots,
    }
```

按 $P = N$ 分配线程运行 $\log_2 N$ 拍同步屏障会锁定 $\Theta(N \log N)$ 线程步槽位；按布伦特定理取粗化因子 $c = \Theta(\log N)$ 先在每线程寄存器内跨步合并累加，可将总驻留槽位压回最优 $\Theta(N)$。

## 启动开销气泡、持久化网格与寄存器预取流水

<!-- 大纲 持久化网格与软件流水 -->

![](fig/persistent_grid.svg){width=75%}

微秒级小核函数逐个发射会使设备陷入等待主机驱动队列的空泡；持久化网格固定常驻线程块并通过执行图单次提交消除核间气泡，循环内寄存器预取则重叠了显存长延迟与片上算术。

## 网格跨步常驻核函数与 Welford 单遍在线方差

::: {.并排 left=50%}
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
```
:::

网格跨步循环以固定常驻线程平滑覆盖任意非整除数组并保持合并访存；Welford 递推在单遍扫描内避开大平方数直接相减，消除灾难性数值相消。

## 残差原位融合均方根归一化片上数据流

<!-- 大纲 高频归一化与流式损失算子 -->

![](fig/fused_norm.svg){width=74%}

未融合路径令激活张量跨片外显存总线往返七至九次；残差原位融合核函数单趟合并读入输入与旧残差，经寄存器与线程束洗牌求出均方根倒数后单趟写出新残差流与归一化输出。

## 大词表分块流式在线交叉熵与融合反向重算

![](fig/streaming_xent.svg){width=74%}

全量实例化 $128\text{K}$ 大词表对数几率矩阵动辄耗费十余吉字节显存；沿词表分块流式更新在线统计量与重缩放加权梯度可将中间缓冲压至兆字节级，反向核函数借片上轻量重算省去激活读写。

## 逐点自动代码生成与 W4A16 寄存器即时反量化

<!-- 大纲 代码生成与量化反量化融合 -->

![](fig/w4a16_dequant.svg){width=75%}

逐点代码生成模板将向量化跨步访存骨架与寄存器内联表达式解耦以消除手写组合爆炸；W4A16 融合核函数将子字节解包并入矩阵读取阶段，避免独立反量化写回片外显存的流量倒挂。

## 半精度指数偏置魔数与无分支即时反量化内积

::: {.并排 left=46%}
```python
def fast_fp16_magic_dequant(q4, zero_point=8):
    """利用 IEEE-754 半精度指数偏置魔数 0x6400 在寄存器内无分支还原有符号浮点整数。"""
    fp16_bits = 0x6400 | (q4 & 0x0F)
    val_plus_1024 = struct.unpack("<e", struct.pack("<H", fp16_bits))[0]
    return val_plus_1024 - (1024.0 + zero_point)
```

```python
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
:::

将 `4` 比特整数按位或拼入半精度常数 `0x6400` 直接构造浮点值 $1024 + q$，仅凭普通半精度减法与缩放乘加即可绕开慢速整转浮单元并即时累加。
