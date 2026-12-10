# 张量核心与异步矩阵乘流水

## 本小节讲什么

- 张量核心：为什么有、一条指令算了什么
- 怎么把大矩阵乘喂给它：WMMA / MMA / 分层切块
- 五代演进：协同范围、操作数位置、数值格式
- 异步流水：TMA、mbarrier、簇、线程束专用化
- Blackwell 新机制：TMEM、块缩放、CLC

## 为什么要一个矩阵单元（一）：摊薄指令开销

一条指令里，控制开销相对有效运算的比例：

| 指令 | 开销比 |
| --- | ---: |
| 半精度 FMA | ~2000% |
| 半精度 DP4（四元点积） | ~500% |
| 半精度 $4\times4$ MMA | ~27% |

- 结论：一条指令覆盖的运算量放大两个数量级，开销就可忽略
- 推论：每代张量核心的指令形状都在变大

## 为什么要一个矩阵单元（二）：搬运更贵

- 整数运算 ~1 pJ，浮点运算 ~20 pJ
- 片上 1 mm 外的小 SRAM 读 64 位 ~26 pJ
- 低功耗移动 DRAM 读 64 位 ~1200 pJ
- $4\times4\times4$ MMA：读 32 个元素，做 64 次乘加
- 矩阵指令在**指令级**就做了数据复用

## CUDA 核心与张量核心的分工

- CUDA 核心：下标运算、控制流、逐元素数学、归约、softmax 内部
- 张量核心：整块矩阵一次算完 $D = AB + C$
- H100：CUDA 核心 FP32 约 67 TFLOP/s
- H100：BF16 张量核心密集约 989 TFLOP/s，相差约 15 倍
- **两个峰值不能画在同一条屋顶线顶上**

## 两个峰值的常见误读

- 拿逐元素算子的实测去比张量核心峰值 → 无意义
- GEMM 只跑出 CUDA 核心量级 → 张量核心没被用上
- 实测：A6000 上 $N\times N\times N$ 矩阵乘，$N$ 大时张量核心快约 3.8 倍
- 矩阵指令的优势需要足够大的矩阵才兑现

## 存疑：不要套错峰值公式

- 有资料把“每周期 64 FLOPS”当成 FP32 张量核心吞吐
- 64 是**每周期乘加次数**，折成 FLOP 要 ×2
- 对应的是 FP16 输入、FP32 累加的混合精度通路
- 算峰值要同时对齐：精度、单元类型、FMA 还是 FLOP

## 第一代张量核心：$4\times4\times4$

$$D_{4\times4} = A_{4\times4} \times B_{4\times4} + C_{4\times4}$$

- $A$、$B$ 为 FP16；$C$、$D$ 可 FP16 或 FP32
- 一次 = $4{\times}4{\times}4 = 64$ 次乘加 = 128 次浮点运算
- V100 一个 SM：8 个张量核心 → 512 乘加/周期

## 峰值怎么算（V100 / A100）

$$N_{\mathrm{SM}} \times N_{\mathrm{TC/SM}} \times \mathrm{FMA/cycle} \times 2 \times f$$

- V100：$80 \times 8 \times 64 \times 2 \times 1.53\,\mathrm{GHz} \approx 125$ TFLOP/s
- A100：每 SM 4 个核心，每核心 256 乘加/周期（$8{\times}4$ 乘 $4{\times}8$）
- A100：$108 \times 4 \times 256 \times 2 \times 1.41\,\mathrm{GHz} \approx 312$ TFLOP/s
- H100：每 SM 再翻倍 → 公布约 989 TFLOP/s（BF16 密集）
- 对不上，就是某个变量理解错了

## 电路：乘加阵列加累加树

$$D_{0,0} = A_{0,0}B_{0,0} + A_{0,1}B_{1,0} + A_{0,2}B_{2,0} + A_{0,3}B_{3,0} + C_{0,0}$$

- 横放 16 位寄存器存输入与中间数据
- 竖放 32 位寄存器存累加结果
- **高精度累加寄存器紧贴乘法器**
- 一行乘一列 = 四条流水线；整块 $4\times4$ = 16 组拼成阵列

## 流水线上同时有四个数据

- 乘法阶段：从寄存器读两个操作数
- Round 阶段：把结果写回寄存器
- 某一时刻流水线上有 2 读 + 2 写
- 本质：**循环在空间上铺开成了电路**
- 对比 Pascal：一个元素乘一行，每周期出一列部分积

## 混合精度的确切含义

- 乘法用低精度（FP16），累加用高精度（FP32）
- 为什么：长 K 维连加若用 FP16，舍入误差积累甚至溢出
- 乘法只一次运算，低精度影响可控
- 训练侧配套：FP32 主副本 + loss scaling + FP32 更新
- **有张量核心是混合精度训练能加速的硬件前提**

## 张量核心在 SM 里的位置

- Volta：一个 SM 分 4 个子核（sub core）
- 子核含 CUDA 核心、SFU、线程束调度器、张量核心
- 普通算术指令经**数学分发单元**派发
- WMMA 指令：**线程束调度器直接触发张量核心**，绕过分发单元
- 结果写回寄存器文件，再经 MIO 通路与共享内存通信

## 为什么接口是 $16\times16\times16$

- 硬件一次只算 $4\times4\times4$
- 但程序控制不到单个张量核心（开销会吃光收益）
- CUDA 的最小协同单位是**线程束**（32 线程）
- 一个线程束打包一组张量核心，一条指令完成较大形状
- 心法：操作的是**线程束**和**片段**，不是线程和元素

## WMMA API

```cuda
template<typename Use, int m, int n, int k,
         typename T, typename Layout = void> class fragment;

void load_matrix_sync (fragment<...>&, const T* mptr, unsigned ldm);
void store_matrix_sync(T* mptr, const fragment<...>&, unsigned ldm, layout_t);
void fill_fragment    (fragment<...>&, const T& v);
void mma_sync         (fragment<...>& d, const a, const b, const c);
```

- `fragment` 角色：`matrix_a` / `matrix_b` / `accumulator`
- `_sync` = 线程束级集合操作，不能放在部分线程的分支里

## WMMA 分块矩阵乘骨架

```cuda
fragment<matrix_a, 16,16,16, half, row_major> frag_a;
fragment<matrix_b, 16,16,16, half, col_major> frag_b;
fragment<accumulator, 16,16,16, float>        frag_acc;
fill_fragment(frag_acc, 0.0f);

for (int k = 0; k < K; k += 16) {
    load_matrix_sync(frag_a, A + warp_m*16*K + k, K);
    load_matrix_sync(frag_b, B + warp_n*16*K + k, K);
    mma_sync(frag_acc, frag_a, frag_b, frag_acc);
}
store_matrix_sync(C + ..., frag_acc, N, mem_row_major);
```

- 骨架要点：累加器片段整个 K 循环留在寄存器里

## 往下一层：PTX 的 MMA 指令

- 代表：`mma.sync.aligned.m16n8k16`
- 整个线程束协同执行
- PTX 规定 $A$、$B$、$C/D$ 如何分布到 32 个线程的寄存器
- 线程持有的那部分 = **寄存器片段**
- 代价是复杂，收益是可控

## $C/D$ 片段布局（m16n8k16）

设 $g = l \mathbin{//} 4$，$t = l \bmod 4$，每线程持 4 个 FP32：

$$(g, 2t),\quad (g, 2t{+}1),\quad (g{+}8, 2t),\quad (g{+}8, 2t{+}1)$$

- 32 线程分 8 组、每组 4 个；第 $g$ 组管第 $g$、$g+8$ 行
- 组内第 $t$ 个线程管第 $2t$、$2t+1$ 列
- 例：线程 5 → $g{=}1$、$t{=}1$ → $(1,2),(1,3),(9,2),(9,3)$

## $A$ 与 $B$ 片段布局

- $A$（$16\times16$）每线程 8 个 FP16，两两打包进 32 位寄存器：
  $(g, 2t{+}\{0,1\})$、$(g{+}8, 2t{+}\{0,1\})$、$(g, 2t{+}\{8,9\})$、$(g{+}8, 2t{+}\{8,9\})$
- $B$（$16\times8$）每线程 4 个：$(2t{+}\{0,1\}, g)$、$(2t{+}\{8,9\}, g)$
- $B$ 的 $g$ 决定 $n$，$t$ 与寄存器号共同决定 $k$
- 布局是**硬件固定规则**，放错位置结果直接错

## `ldmatrix`：从共享内存拼片段

```text
ldmatrix.sync.aligned.m8n8.x1.shared.b16
ldmatrix.sync.aligned.m8n8.x2.shared.b16
ldmatrix.sync.aligned.m8n8.x4.shared.b16
```

- `.x1/.x2/.x4` 装入 1/2/4 个 $8\times8$ 矩阵
- **提供地址和接收数据是两个角色**
- 第 $m$ 个矩阵第 $r$ 行的地址由线程 $m\cdot8+r$ 提供
- 数据分布到全部 32 线程：`row = l//4`，列 `2(l%4), 2(l%4)+1`

## `ldmatrix` 的两个细节

- `.trans`：按列主序装入每个 $8\times8$ 块，省掉显式转置
- 反方向 `stmatrix`（寄存器 → 共享内存）是 Hopper `sm_90` 才有
- 也可以用普通 load 自己拼，但要自己实现跨通道分发

## 共享内存布局的冲突

- 普通存操作喜欢沿行连续写
- `ldmatrix` 要跨行读
- $(8,64)$ FP16 分块：每行正好 128 字节
- 行距 128 字节 → 固定一列的 8 个元素落在同一存储体 → 8 路冲突
- Ampere 做法：手写 XOR 地址变换（swizzle）打散
- Hopper 之后由描述符与 TMA 接管

## 用小 MMA 拼大矩阵乘

目标：用 `m16n8k16` 算 $16\times16\times32$

- $A$（$16\times32$）沿 K 切两块 $16\times16$
- $B$（$32\times16$）切四块 $16\times8$（K 两块 × N 两块）
- $C$（$16\times16$）切两块 $16\times8$
- 共 4 条 MMA 指令，每个 $C$ 块收两条
- **顺序无关**（累加可交换）→ 发射顺序可为掩盖延迟重排

## 两层接口的取舍

| | WMMA | MMA（PTX） |
| --- | --- | --- |
| 形状 | 固定少数几种 | 指令族，细到 `m16n8k16` |
| 片段布局 | 不可见 | PTX 明确规定 |
| 装载 | `load_matrix_sync` | 自己用 `ldmatrix` 拼 |
| swizzle | 不可控 | 可手写 XOR |
| 适用 | 快速上张量核心 | 追求接近峰值 |

## 分层切块：外层循环

```cpp
for (int mb = 0; mb < M; mb += Mtile)
  for (int nb = 0; nb < N; nb += Ntile)
    for (int kb = 0; kb < K; kb += Ktile)
      for (int k = 0; k < Ktile; ++k)
        for (int i = 0; i < Mtile; ++i)
          for (int j = 0; j < Ntile; ++j)
            C[mb+i][nb+j] += A[mb+i][kb+k] * B[kb+k][nb+j];
```

## 三级映射

- **线程块级**：领走 $D$ 的一个 $M_\text{tile}\times N_\text{tile}$ 分区，K 维迭代累加
  - 每轮全块协作把 $A$、$B$ 的条带搬进共享内存
- **线程束级**：块内分块再切给各线程束，装片段 → 调张量核心 → 累加器留寄存器
  - 关键：装载速度要跟得上计算速度
- **线程级**：落到每线程的几个寄存器，按片段布局分发

## 结果回收路径

- 累加器片段 → 共享内存（`store_matrix_sync`）
- 共享内存里做跨线程束拼接与累积
- 整块写回全局内存，块间在全局内存拼成 $D$
- 为什么不直接从寄存器写全局内存：
  - 片段布局下每线程的元素在输出里不连续
  - 先重排成行连续，再合并写出才能跑满带宽

## 计算强度为什么救了矩阵乘

$N\times N$ 矩阵乘，$b$ 为每元素字节数：

$$\text{计算强度} = \frac{2N^3 - N^2}{3N^2 b} \approx \frac{2N}{3b}$$

- **随边长线性增长** → 矩阵乘能用好张量核心
- 逐元素算子：计算强度是常数 → 永远受带宽限制
- 全对全交换：线程不独立，强度升但伴随大量通信

## 平衡计算强度表

| 层级 | 带宽（GB/s） | 平衡强度（CUDA 核心） | 平衡强度（张量核心） |
| --- | ---: | ---: | ---: |
| L1 | 19 400 | 8 | 32 |
| L2 | 4 000 | 39 | 156 |
| HBM | 1 555 | 100 | 401 |
| NVLink | 300 | 520 | 2 080 |
| PCIe | 25 | 6 240 | 24 960 |

- 同一层级，启用张量核心把所需强度提高约 4 倍

## 由平衡点反推分块边长

- 张量核心不是免费加速：它**要求**更大的分块
- 代回 $2N/(3b)$，FP16（$b=2$）：
  - 留在 L1 喂饱张量核心：$N \gtrsim 96$
  - 数据只在 HBM：$N \gtrsim 1200$
- 解释了为什么现代核函数用 $128\times128$、$256\times256$ 的分块
- **存疑**：表中两列的精度口径在各资料里不一致，按量级与比例使用

## 五代演进总表

| 代次 | 指令 | 协同范围 | A/B 来源 | 累加器 |
| --- | --- | --- | --- | --- |
| Volta | `HMMA`/WMMA | 线程束 | 寄存器 | 寄存器 |
| Turing | `HMMA`/`IMMA` | 线程束 | 寄存器 | 寄存器 |
| Ampere | `mma.sync` | 线程束 | 寄存器（`ldmatrix`） | 寄存器 |
| Hopper | `wgmma.mma_async` | 线程束组（128） | 共享内存（描述符）或寄存器 | 寄存器 |
| Blackwell | `tcgen05.mma` | 单线程发起，可跨 CTA 对 | 共享内存为主 | 张量内存 |

## 数值格式的演进

- Volta：FP16 乘、FP32 累加
- Turing：INT8、INT4、INT1（二值）
- Ampere：TF32（8 位指数 + 10 位尾数）、BF16、2:4 结构化稀疏
- Hopper：FP8 + Transformer 引擎
- Blackwell：FP6、FP4、微缩放 MX / NVFP4

## Volta 与 Turing

- Volta：子核内 2 个 $4\times4\times4$ 核心，调度器直接触发
- 一个张量核心服务 8 个线程（线程束内按四对分组）
- Turing：格式扩到 INT8/INT4/INT1，大范围混合精度推理可行
- Turing：FP16 **快速路径**，压掉 Volta 上 4–8 周期的 GEMM 延迟
- Turing：线程私有寄存器可被透明共享，减少重复副本

## Ampere：怎么把数据送到张量核心

- 每子核只留 1 个张量核心，但由完整 32 线程服务
- 线程间数据搬运次数减少，每周期吞吐更大
- `LDGSTS`：**全局内存直达共享内存**
- 之前必须 全局 → 寄存器 → 共享内存，浪费寄存器又拉长时延
- 软件层 `cp.async` 可从 L2 直送共享内存
- “搬运与计算解耦”的第一步，但仍是软件流水

## Hopper：两件结构性的事

- 指令从线程束级升到**线程束组级**（`wgmma.mma_async`，128 线程）
- $B$（可选 $A$）**不再先进寄存器**，经矩阵描述符从共享内存直读
- 两种形态：SS（A、B 都在 SMEM）/ RS（A 在寄存器）
- 累加器仍在线程束组寄存器里

## Hopper 矩阵描述符（64 位）

| 字段 | 含义 |
| --- | --- |
| matrix start address | 矩阵在共享内存里的起始地址 |
| leading dim byte offset | 沿主维到下一组数据的字节偏移 |
| stride dim byte offset | 沿步长维的字节偏移 |
| matrix base offset | 起点在重复 swizzle 图样中的位置 |
| swizzle mode | 无 / 32B / 64B / 128B |

- 三个地址字段以 16 字节为单位编码
- **描述符必须与共享内存里的实际字节摆放完全一致**

## Blackwell：累加器搬出寄存器

- `tcgen05.mma` 单线程语义：一个线程发起，硬件完成整块
- 结果写**张量内存**（TMEM）
- `sm_100a`：每 CTA 128 个 Lane 行 × 最多 512 个 Col 列，每格 32 位
- 动机：累加器片段整个主循环占着寄存器，分块越大越撑不住
- 尾声用 `tcgen05.ld` 读回寄存器做转换与写出

## Blackwell 的低精度策略

- FP4 用于推理；FP6 算力不比 FP8 高，但数据小 25%
- **大模型推理的主要约束是内存容量，不是算力**
- MX 微缩放：$k$ 个元素共享一个缩放因子（典型 $k=32$）
- 相当于不带偏移的分块量化
- MXFP4：每标量平均 $4 + 8/32 = 4.25$ 比特

## 贯穿五代的一条隐线

- 张量核心吞吐**每代翻倍**
- 全局内存加载延迟**不降反升**（并发度上去、排队更严重）
- 结论：必须在片上缓冲更多数据
- 每 SM 共享内存：96 KB（Maxwell）→ 164 KB（A100）→ 228 KB（H100）
- 再大就只能让多个 SM 协作 → 下一个主题

## 存疑：代际数字的分歧

- “每个张量核心服务多少线程”“某代每周期多少 MAC”各资料说法不一
- 同一份资料里 V100 的两处数字互相对不上
- 可确定：协同范围 8 线程 → 线程束 → 线程束组 → 单线程发起
- 可确定：每 SM 吞吐代代翻倍
- 校验办法：套峰值等式，对不上就不采信
- 另有资料把 NVLink 归到 Ampere，实为 Pascal/P100（2016）

## 异步矩阵乘：共享内存描述符与 TMA

- `wgmma` 经 64 位矩阵描述符从共享内存直读 → 不再需要 `ldmatrix`
- **TMA**：一条指令搬一个矩形块，只需张量映射描述符 + 本次块坐标
- 发起时只有被选中的一个线程参与，其余被屏蔽；引擎异步搬运
- 三个收益：线程不参与搬运（省 127 个线程）、专用 DMA 填满访存流水、
  搬运时顺带换址（`物理扇区 = 逻辑扇区 XOR 行号`）
- 限制：`SWIZZLE_128B` 原子为 8 行 × 128 字节 → 最内层连续维 ≤ 128 字节
- 绕开办法：三维 TMA，把 `(row, j)` 看成 `(j//64, row, j%64)`
- 实测：$2048^3$ GEMM 从 6.0 ms 到 0.052 ms，约 116 倍

## mbarrier：到达计数、字节数与相位

- 四个状态：期望到达数 / 还缺的到达数 / 待传字节数 / 相位
- 相位完成条件：缺的到达数 $=0$ **且** 待传字节数 $=0$，完成后自动翻相位
- 三条到达路径：线程 `arrive`、TMA `arrive.expect_tx(bytes)`、
  张量核心 `tcgen05.commit...mbarrier::arrive`
- 相位奇偶区分“同一屏障的第几轮”；不同屏障翻转节奏不同
- 每级配一对 `full[stage]` / `empty[stage]`（数据就绪 / 缓冲可复用）
- TMA 存方向不用屏障：提交组 + `wait_group 0` 确认源可复用

## 簇、分布式共享内存与线程束专用化

- 簇：协同调度的一组 CTA；DSMEM 跨 SM 直读对方共享内存
- 双 CTA 协同 MMA（`cta_group::2`）：带宽不变，输出元素翻四倍
- TMA 多播：一次全局读送达簇内多个 CTA
- 专用化：装载 / MMA / 写回各占不同线程束，四个屏障衔接
  （`tma2mma`、`mma2tma`、`mma2ld`、`ld2mma`）
- 写回内部用具名屏障 `bar.sync 10, 128`（`cta_sync` 会死锁）
- `setmaxnreg`：发指令的组降到 48，softmax 组升到 200

## 流水深度的代价与实测收益

- 每级共享内存：$128\times128$ 输出、$BLK_K{=}64$、FP16 → 32 KB
- 深度 4 ≈ 160 KB，深度 6 ≈ 224 KB，逼近 B200 单 SM 的 228 KB
- 深不一定快，还可能让分块根本启动不起来
- B200、$M{=}N{=}K{=}4096$、FP16：70 ms → TMA 0.49 ms →
  专用化 0.23 ms → 双 CTA 簇 0.104 ms → 双消费者 0.094 ms（持平 cuBLAS）

## Blackwell 数据通路与必须加的屏障

```text
GMEM --TMA--> SMEM --tcgen05.mma--> TMEM
TMEM --tcgen05.ld--> Reg --store--> SMEM --TMA store--> GMEM
```

- TMEM 不能直接写全局内存
- 线程写 SMEM → MMA 读：`cta_sync()` + `fence.after_thread_sync()`
- MMA 写 TMEM → 线程读：等 mbarrier + 同一条栅栏
- `cta_sync()` 只同步线程；**栅栏才桥接线程可见与硬件可见**

## `tcgen05.mma` 与张量内存

- 操作数：`[d-tmem]`、`a-desc`/`b-desc`、`idesc`、`enable-input-d`
- K 循环首轮 `enable-input-d=false`（$D=AB$），其后 true（$D=AB+D$）
- 累加器落位由 `cta_group`、M、密集/稀疏、是否 `.ws` 四者决定
- TMEM 沿 Col 分配，列数 ∈ {32,64,128,256,512}，后次不得多于前次
- 分配是线程束集合操作；用完先 `relinquish_alloc_permit` 再 `dealloc`
- 四个线程束各只看 32 个 Lane 窗口 → 读满 128 Lane 需 128 线程协作
- `ld`/`st` 异步：用寄存器前 `wait::ld`，复用 TMEM 前 `wait::st`

## 块缩放低精度矩阵乘

- MXFP8：沿 K 每 32 元素共享一个 E8M0 因子
- NVFP4：沿 K 每 16 个 E2M1 元素共享一个 E4M3 因子
- 等价于 `A_low · SFA[m, k//K_blk]`、`B_low · SFB[n, k//K_blk]` 后做乘加
- 因子必须进 TMEM：`GMEM --TMA--> SMEM --tcgen05.cp--> TMEM`
- 三层重复：32 Lane 基础块打包 → `.warpx4` 多播四分区 → 字内 `scale_vec`
- CTA 对里：`SFA` 按 M 切分，`SFB` 多播给两个 CTA

## 启动控制与缓存控制

- CLC：`try_cancel.async` 取消**尚未启动**的 CTA/簇并接管其坐标
- 被取消者从未开始 → 无状态迁移；响应 16 字节异步写 SMEM，用 mbarrier 跟踪
- 先 `is_canceled` 判成功再 `get_first_ctaid`；失败后必须退出循环
- 关键：**先发请求再算当前分块**，用计算盖住调度延迟
- PDL：前核触发后，后核先做无依赖的准备；只是机会，运行时仍可串行
- L2：只读一次用 `evict_first`、反复读用 `evict_last`
- `discard.global.L2`：临时分块用完直接丢弃不写回，但数据变不确定

## 小结

- 张量核心的存在理由：摊薄指令开销 + 指令级的数据复用
- 编程的对象是线程束与片段，布局是硬件固定规则
- 分层切块的依据是计算强度，张量核心把平衡点推高约 4 倍
- 五代主线：协同范围放大、操作数越来越靠近存储、累加器搬离寄存器
- 现代核函数的形状：几个异步引擎各跑各的，靠屏障相位交接
