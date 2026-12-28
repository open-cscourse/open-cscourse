# 卷积算法与优化

## 本节逻辑脉络与核心问题

<!-- 大纲 数学定义与朴素实现瓶颈 -->

![](fig/roadmap.svg){width=74%}

二维滑动窗口重叠造成朴素循环访存跳跃且难以充分驱动硬件矩阵单元。本节依次剖析数学模型与托普利茨等价、隐式 GEMM 归约、Winograd 变换降乘与端侧零拷贝微内核。

## 多通道二维互相关与托普利茨矩阵等价表示

![](fig/conv_toeplitz.svg){width=76%}

输出空间尺寸满足 $H_{\text{out}} = \lfloor (H + 2 p_H - d_H(K_H - 1) - 1)/s_H \rfloor + 1$；线性卷积等价于双层分块托普利茨稀疏矩阵乘，工程上需重组输入窗口以消去结构零。

## 显式 Im2Col 全局膨胀与隐式 GEMM 片上坐标换算

<!-- 大纲 Im2Col 归约与隐式 GEMM -->

![](fig/im2col_implicit.svg){width=74%}

显式 Im2Col 复用 7.4.2 矩阵乘算力但令片外中间显存膨胀约 $K_H \times K_W$ 倍；隐式 GEMM 在搬入片上共享内存时即时反解坐标，彻底消除全局展开缓冲区。

## 隐式 GEMM 的片上即时坐标反解与越界补零

```python
def implicit_im2col_fetch(x, Cin, H, W, Hout, Wout, Kh, Kw, pad, stride, dilation, kg, ng):
    """将线性矩阵乘坐标 (kg, ng) 即时反解为原始输入特征图坐标并完成越界补零读取。"""
    ci, rem = kg // (Kh * Kw), kg % (Kh * Kw)
    r, s = rem // Kw, rem % Kw
    n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
    oh, ow = sp // Wout, sp % Wout
    ih = oh * stride + r * dilation - pad
    iw = ow * stride + s * dilation - pad
    if 0 <= ih < H and 0 <= iw < W:
        return x[((n * Cin + ci) * H + ih) * W + iw]
    return 0.0
```

线程块加载分块时由 $(k_g, n_g)$ 即时反解 $(n, c_{\text{in}}, h_{\text{in}}, w_{\text{in}})$ 并对越界位补零；逐通道深度卷积因算术强度骤降则改用原地寄存器滑动窗口核函数。

## 二维 Winograd 快速卷积的四阶段变换域流水

<!-- 大纲 Winograd 快速卷积算法 -->

![](fig/winograd_flow.svg){width=75%}

利用逆变换线性性将跨通道求和移入变换域，化为 16 个独立批量矩阵乘，使 $F(2 \times 2, 3 \times 3)$ 单块每对通道乘法从 36 次降至 16 次（即原来的 $4/9$）。

## Winograd 纯加减正逆变换与数值稳定边界

::: {.并排 left=48%}
```python
def _bt_1d(d0, d1, d2, d3):
    return [d0 - d2, d1 + d2, d2 - d1, d1 - d3]


def _at_1d(m0, m1, m2, m3):
    return [m0 + m1 + m2, m1 - m2 - m3]
```

```python
def winograd_transform_input_4x4(d):
    """对 4x4 输入窗口执行 V = B^T d B 二维纯加减变换，在线阶段零通用乘法。"""
    cols = [_bt_1d(d[0][c], d[1][c], d[2][c], d[3][c]) for c in range(4)]
    return [_bt_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(4)]


def winograd_inverse_4x4(m):
    """对 4x4 变换域乘积块执行 Y = A^T M A 二维逆变换，还原 2x2 空间输出子块。"""
    cols = [_at_1d(m[0][c], m[1][c], m[2][c], m[3][c]) for c in range(4)]
    return [_at_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(2)]
```
:::

在线正逆变换仅含纯加减且可结合 `NCHWc` 向量化；继续放大分块会令范德蒙德矩阵条件数激增，在半精度浮点下显著放大舍入误差。

## 端侧零拷贝指针表间接卷积架构

<!-- 大纲 端侧微内核与间接卷积 -->

![](fig/indirect_conv.svg){width=75%}

依托 `NHWC` 连续通道切片，用尺寸仅为 $(N H_{\text{out}} W_{\text{out}}) \times (K_H K_W)$ 的指针表与单份共享零向量替代像素复制，形状固定时跨帧推理无需重建指针表。

## 无越界分支的间接卷积微内核实现

```python
def indirect_conv2d_nhwc(w_ohwi, table, N, Hout, Wout, Cin, Cout, Kh, Kw):
    """执行无越界分支的间接卷积微内核，按指针表流式读取连续通道切片完成点积。"""
    K_sp, Ng = Kh * Kw, N * Hout * Wout
    out_nhwc = [0.0] * (Ng * Cout)
    for out_pos in range(Ng):
        row_ptrs = table[out_pos * K_sp : (out_pos + 1) * K_sp]
        for co in range(Cout):
            w_base, acc = co * K_sp * Cin, 0.0
            for k_idx, (buf, base_off) in enumerate(row_ptrs):
                wk = w_base + k_idx * Cin
                acc += sum(buf[base_off + ci] * w_ohwi[wk + ci] for ci in range(Cin))
            out_nhwc[out_pos * Cout + co] = acc
    return out_nhwc
```

微内核顺序解引用指针并连续流式读取 $C_{\text{in}}$ 个通道，内层循环省去一切边界判断与步幅膨胀地址运算，以单一微内核统一支持各类卷积超参数。

## 低比特量化微内核的权重行和零点离线抵消

```python
def precompute_quant_bias_i32(qw_i8, zx, zw=0, orig_bias_i32=0):
    """离线预计算权重行和零点补偿项并折入 32 位整数通道偏置。"""
    K = len(qw_i8)
    weight_sum = sum(qw_i8)
    return orig_bias_i32 - zx * weight_sum + K * zx * zw


def quantized_dot_int8_microkernel(qx_u8, qw_i8, effective_bias_i32, zw=0):
    """在不将 8 位输入拓宽减零点的前提下，用纯 8 位乘加配合预计算偏置还原精确点积。"""
    raw_mac = sum(qx * qw for qx, qw in zip(qx_u8, qw_i8))
    if zw == 0:
        return raw_mac + effective_bias_i32
    return raw_mac - zw * sum(qx_u8) + effective_bias_i32
```

将 $-z_x \sum q_w + K z_x z_w$ 离线折入 32 位整数有效偏置，免去内层循环将 8 位操作数拓宽至 16 位做减法，直接跑满硬件 8 位字节内积指令。
