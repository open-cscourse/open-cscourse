# 卷积算法与优化

## 多通道二维互相关与托普利茨等价结构

<!-- 大纲 代数结构与朴素瓶颈 -->

![](fig/conv_toeplitz.svg){width=64%}

深度学习二维卷积算子实现无滤波器翻转的多通道离散互相关，在零填充 $(p_H, p_W)$、步幅 $(s_H, s_W)$ 与空洞膨胀 $(d_H, d_W)$ 下输出高度满足 $H_{\text{out}} = \lfloor (H + 2 p_H - d_H(K_H - 1) - 1)/s_H \rfloor + 1$。

空间权重共享令线性卷积严格等价于双层分块托普利茨稀疏矩阵乘 $\operatorname{vec}(Y) = T(W)\operatorname{vec}(X)$，在 $224 \times 224$ 特征图与 $3 \times 3$ 核下结构稀疏度逾 99.98%，工程上必须重组窗口消去结构零。

## 朴素七重循环卷积实现与算术强度核算

::: {.并排 left=55%}
```python
def direct_conv2d_nchw(x, w, N, Cin, H, W, Cout, Kh, Kw, pad=0, stride=1, dilation=1):
    """采用朴素七重循环计算 NCHW 排布下的多通道二维互相关输出。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    out = [0.0] * (N * Cout * Hout * Wout)
    for n in range(N):
        for co in range(Cout):
            for oh in range(Hout):
                for ow in range(Wout):
                    acc = 0.0
                    for ci in range(Cin):
                        for r in range(Kh):
                            for s in range(Kw):
                                ih = oh * stride + r * dilation - pad
                                iw = ow * stride + s * dilation - pad
                                if 0 <= ih < H and 0 <= iw < W:
                                    x_idx = ((n * Cin + ci) * H + ih) * W + iw
                                    w_idx = ((co * Cin + ci) * Kh + r) * Kw + s
                                    acc += x[x_idx] * w[w_idx]
                    out[((n * Cout + co) * Hout + oh) * Wout + ow] = acc
    return out
```

整层总浮点运算量为 $2 N C_{\text{out}} H_{\text{out}} W_{\text{out}} C_{\text{in}} K_H K_W$；典型 256 通道半精度残差层每字节片外数据可支撑超 $1100\text{ FLOPs}$，理论算术强度远高于硬件屋顶线平衡拐点。

朴素循环跨行跳跃步幅 $W$、跨通道跳跃平面 $H \times W$，将重叠像素逐出一级缓存导致重复读取 $K_H K_W$ 次，且内层边界分支与碎片循环难以驱动硬件张量核心。
:::

## 朴素跳跃访存失配与显式 Im2Col 显存膨胀

<!-- 大纲 Im2Col 与隐式 GEMM -->

![](fig/im2col_expansion.svg){width=64%}

显式 Im2Col 保持 OIHW 权重物理内存不动、仅重塑为 $C_{\text{out}} \times (C_{\text{in}} K_H K_W)$ 左矩阵，并将全部三维滑动窗口提取拉直为 $(C_{\text{in}} K_H K_W) \times (N H_{\text{out}} W_{\text{out}})$ 的稠密右矩阵 $\operatorname{Col}$。

归约后可直接调用 7.4.2 稠密分块 GEMM 发挥张量核心峰值算力，但在片外 HBM 显式物化 $\operatorname{Col}$ 会令特征图内存膨胀约 $K_H \times K_W$ 倍（$3 \times 3$ 核膨胀 9 倍）并多耗一轮全局读写带宽。

## 显式 Im2Col 矩阵乘归约核函数实现

::: {.并排 left=55%}
```python
def im2col_explicit_gemm(x, w, N, Cin, H, W, Cout, Kh, Kw, pad=0, stride=1, dilation=1):
    """在全局缓冲区显式展开滑动窗口列矩阵 Col，再调用通用矩阵乘完成卷积。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    Kg, Ng = Cin * Kh * Kw, N * Hout * Wout
    col_buf = [0.0] * (Kg * Ng)
    for n in range(N):
        for oh in range(Hout):
            for ow in range(Wout):
                ng = (n * Hout + oh) * Wout + ow
                for ci in range(Cin):
                    for r in range(Kh):
                        for s in range(Kw):
                            ih = oh * stride + r * dilation - pad
                            iw = ow * stride + s * dilation - pad
                            if 0 <= ih < H and 0 <= iw < W:
                                kg = (ci * Kh + r) * Kw + s
                                col_buf[kg * Ng + ng] = x[((n * Cin + ci) * H + ih) * W + iw]
    out = [0.0] * (N * Cout * Hout * Wout)
    for co in range(Cout):
        for ng in range(Ng):
            acc = sum(w[co * Kg + kg] * col_buf[kg * Ng + ng] for kg in range(Kg))
            n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
            out[(n * Cout + co) * (Hout * Wout) + sp] = acc
    return out, len(col_buf)
```

浅层 $C_{\text{in}} = 3$ 配合 $7 \times 7$ 或 $3 \times 3$ 滤波器后归约维 $K_g$ 扩至 147 或 27，越界补零在展开阶段一次性消解，后续 GEMM 全程规整无分支。

空间分块展开可通过固定上限（如 32 MiB）循环复用缓冲区避免显存溢出，但多次切块写入与重读仍需往返片外全局显存。
:::

## 隐式 GEMM 片上坐标反解与深度卷积特例

![](fig/implicit_gemm_tile.svg){width=64%}

隐式 GEMM 保持片外原始 NHWC 输入不动，在线程块向片上共享内存搬运分块时由定点魔数快速商余即时反解 $(k_g, n_g)$ 并谓词补零，以零全局工作区单核启动驱动张量核心。

分组数等于通道数（$G = C_{\text{in}}$）的逐通道深度卷积取消跨通道求和，半精度 $3 \times 3$ 核算术强度跌至约 $4.5\text{ FLOPs/Byte}$，工业算子库改用含光环边界的原地寄存器滑动窗口核函数避免矩阵乘零。

## 隐式 GEMM 片上即时坐标反解与补零实现

::: {.并排 left=55%}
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

主机端预先按 Granlund-Montgomery 算法算妥固定除数的倒数魔数与移位位数，设备端仅凭单条高半字乘法与右移指令即可在两三拍内完成坐标商余拆解。

依托 NHWC 最内层连续通道排布，固定窗口偏移 $(r, s)$ 下沿 $c_{\text{in}}$ 轴可发射 128 位合并异步拷贝指令 `cp.async`，当退化为 $1 \times 1$ 逐点卷积时直接等同于原生稠密 GEMM。
:::

## 二维 Winograd 四阶段变换域批量矩阵乘流水

<!-- 大纲 Winograd 快速卷积 -->

![](fig/winograd_flow.svg){width=64%}

一维最小滤波定理指出以长度 $r$ 核联合计算 $m$ 个相邻步幅 1 输出的乘法下界为 $m + r - 1$；二维 $F(2 \times 2, 3 \times 3)$ 按步幅 2 切取 $4 \times 4$ 重叠窗口，由 $Y_{\text{tile}} = A^{\top}[(G g G^{\top}) \odot (B^{\top} d B)] A$ 重构 $2 \times 2$ 输出。

利用逆变换线性性将跨通道求和移入变换域后，整层转化为 16 个独立的 $(C_{\text{out}}, P, C_{\text{in}})$ 批量矩阵乘，单块每对通道在线乘法由 36 次削减至 16 次（降至 $4 / 9$，理论加速 $2.25$ 倍）。

## Winograd 纯加减正逆变换实现

::: {.并排 left=55%}
```python
def _bt_1d(d0, d1, d2, d3):
    return [d0 - d2, d1 + d2, d2 - d1, d1 - d3]


def _at_1d(m0, m1, m2, m3):
    return [m0 + m1 + m2, m1 - m2 - m3]


def winograd_transform_input_4x4(d):
    """对 4x4 输入窗口执行 V = B^T d B 二维纯加减变换，在线阶段零通用乘法。"""
    cols = [_bt_1d(d[0][c], d[1][c], d[2][c], d[3][c]) for c in range(4)]
    return [_bt_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(4)]


def winograd_inverse_4x4(m):
    """对 4x4 变换域乘积块执行 Y = A^T M A 二维逆变换，还原 2x2 空间输出子块。"""
    cols = [_at_1d(m[0][c], m[1][c], m[2][c], m[3][c]) for c in range(4)]
    return [_at_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(2)]
```

滤波器谱变换 $U = G g G^{\top}$ 在部署期离线预计算，在线输入正变换 $B^{\top} d B$ 与输出逆变换 $A^{\top} M A$ 的系数仅含 $0$ 与 $\pm 1$，全程零在线变换乘法。

在 $8 \times 8$ 偶数特征图上总在线乘法从 $27648$ 次精确降至 $12288$ 次（$2.25$ 倍），配合尾块裁剪在奇数尺寸下同样保持双精度机器误差量级。
:::

## Winograd 范德蒙德数值失稳边界与 NCHWc 协同

![](fig/winograd_cond_nchwc.svg){width=64%}

分块放大至 $F(4 \times 4, 3 \times 3)$ 与 $F(6 \times 6, 3 \times 3)$ 虽将理论乘法加速推至 $4.00$ 倍与 $5.06$ 倍，但更多实数插值节点令范德蒙德矩阵条件数指数级恶化，在 10 位尾数的 FP16 下极易引发相近大数相减有效数字抵消。

多核 CPU 与向量处理器将 Winograd 绑定 7.4.1 的 NCHWc 通道分块排布，使单条 SIMD 向量加减指令同时并行变换 $c$ 个连续通道，保持单位步长连续访存并省去显式转置。

## 端侧零拷贝指针表间接卷积寻址架构

<!-- 大纲 端侧微内核与量化抵消 -->

![](fig/indirect_conv.svg){width=64%}

端侧推理面临狭小 LPDDR/SRAM 预算与 $N = 1$ 固定形状连续帧输入；XNNPACK 采用的间接卷积保持 NHWC 输入原地不动，仅构造尺寸为 $(N H_{\text{out}} W_{\text{out}}) \times (K_H K_W)$ 的轻量指针查找表。

合法偏移直接指向原输入像素连续 $C_{\text{in}}$ 通道切片首地址，越界填充位统一指向全局单份共享零向量 `zero_vec`，工作区体积较显式展开缩小约 $C_{\text{in}}$ 倍且跨帧推理无需重建指针表。

## 无越界分支的间接卷积微内核实现

::: {.并排 left=55%}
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

微内核顺序解引用表内指针并沿连续通道维流式发射 SIMD 向量加载与乘加，最内层循环消除一切越界条件分支与步幅膨胀地址算术。

单一套寄存器驻留微内核即可统一覆盖任意卷积核尺寸、滑动步幅、空洞膨胀与不对称零填充，彻底免除移动端算子库多超参数特化汇编体积膨胀。
:::

## 低比特量化微内核的位宽拓宽瓶颈与离线抵消

![](fig/quant_zero_point.svg){width=64%}

单侧偏态激活需引入非零整数零点 $z_x$ 以铺满 256 个量化台阶并精确表征零填充值；若在内层循环先算 $(q_x - z_x)$，差值越出单字节范围会迫使操作数拓宽至 INT16，阻塞单周期 8 位字节内积指令。

展开内积 $\sum q_x q_w - z_w \sum q_x + (b - z_x \sum q_w + K z_x z_w)$ 后，后两项仅依赖静态权重行和与固定零点，离线折叠进 INT32 偏置（配合对称权重 $z_w = 0$ 消去中间项）即可全速运行纯 8 位 `SDOT` 与 `VPDPBUSD` 指令。

## 量化零点偏置折叠实现与卷积算法选型全景

::: {.并排 left=55%}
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

| 场景特征 | 主力卷积算法 |
| --- | --- |
| 云端通用多通道卷积 | 隐式 GEMM（cuDNN / CUTLASS） |
| 步幅 1 高通道 $3 \times 3$ 核 | Winograd $F(2 \times 2, 3 \times 3)$ |
| 逐通道深度卷积 $G = C_{\text{in}}$ | 原地光环寄存器滑动窗口 |
| 移动端低内存与 INT8 推理 | 指针表间接卷积 + 零点离线折叠 |

工业算子库（7.4.8）并行维护上述多算法候选池，在首次执行或编译期依张量形状、精度位宽与片上缓存容量自动分派最优路径。
:::
