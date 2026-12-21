# 通用并行架构与 NVIDIA GPU

## 流多处理器层次与双屋顶峰值验算

<!-- 大纲 硬件组织与并行层次 -->

![](fig/sm_arch.svg){width=74%}

以 A100（108 SM，40 MB L2，1555 GB/s HBM2）为例，每个 SM 分为 4 个处理块，配有独立线程束调度器、64 KB 寄存器堆、通用浮点单元与张量核心。全卡通用 FP32 峰值 19.5 TFLOP/s，BF16/FP16 张量核心密集峰值 312 TFLOP/s，二者相差 16 倍。

## SIMT 延迟隐藏与分支发散的定量边界

<!-- 大纲 SIMT 执行模型与延迟隐藏 -->

::: {.并排 left=48%}
![](fig/warp_hide.svg){width=88%}

```c
      if (pick >= 0) {
        /* 发射 1 拍计算，并在本轮结束后启动下一轮长延迟访存 */
        busy += C;
        cyc += C;
        step[pick]++;
        ready[pick] = (int)cyc + L;
        if (step[pick] == ITERS) done++;
      }
```
:::

由利特尔定律，当 $L = 200$、$C = 20$ 时需 11 个常驻线程束掩盖延迟（12 束达 100%）。束内分支发散迫使两路径串行，利用率跌至 60%。

## 合并访存事务粒度与共享内存存储体冲突

<!-- 大纲 存储层次与访存机制 -->

::: {.并排 left=48%}
![](fig/mem_bank.svg){width=88%}

```c
    for (int lane = 0; lane < WARP; lane++) {
      int addr_bytes = lane * s * 4;
      int line = addr_bytes / 128;
      if (!seen[line]) { seen[line] = 1; txns++; }
    }
```
:::

全局显存按缓存行发事务，步长 32 时带宽效率跌至 3.1%。共享内存按 4 字节分 32 存储体，填充 1 字或硬件换址可消除 32 路冲突。

## 张量核心代际演进与数据搬运解耦

<!-- 大纲 矩阵计算与异步流水 -->

| 架构代际 | 矩阵单元核心机制 | 关键数据搬运与存储演进 |
|---|---|---|
| Volta（V100） | $4\times4\times4$，64 FP16 MAC/拍，125 TFLOP/s | 经寄存器堆装填操作数与累加 |
| Ampere（A100） | $8\times4\times8$，256 MAC/拍，312 TFLOP/s，2:4 稀疏 | `cp.async` 全局直达共享内存，绕开寄存器 |
| Hopper 与 Blackwell | 线程束组异步矩阵指令、单线程发起矩阵指令 | 线程块簇、TMA 硬件张量搬运、累加器迁入专用张量内存 |

从 Volta 到 Blackwell 的主线十分清晰，即持续扩大单条矩阵指令覆盖面，并将块搬运与累加存储逐步从通用寄存器堆解耦出来。

## 同步装载与双缓冲异步流水实测对照

::: {.并排 left=54%}
![](fig/tc_pipe.svg){width=98%}

```c
      if (!async_double_buf) {
        total_cyc += (long long)ntiles * (T_LOAD + T_COMP) + T_STORE;
      } else {
        /* 预取第 0 块（T_LOAD），中间各块搬运与计算重叠（max(T_LOAD, T_COMP)），末块计算加写回 */
        int step_cyc = (T_LOAD > T_COMP) ? T_LOAD : T_COMP;
        total_cyc += T_LOAD + (long long)(ntiles - 1) * step_cyc + T_COMP + T_STORE;
      }
```
:::

在统一 64×128×128 矩阵乘切片上，双缓冲异步流水将中间块搬运藏入计算区间，总周期由 8704 降至 5632（加速 1.55 倍），张量核心利用率由 47.1% 升至 72.7%。

## 三级带宽阶梯与机架级超节点扩展

<!-- 大纲 片间互连与超节点 -->

![](fig/nvlink_scale.svg){width=78%}

A100 的 HBM2（1555 GB/s）、NVLink 3（600 GB/s）与 PCIe 4.0（63 GB/s）存在数量级断层。NVSwitch 与机架级铜背板超节点（如 NVL72）将数十颗 GPU 统一进高带宽互连域，支撑大模型张量与专家并行。

## 通用大规模并行路线的四维权衡总结

1. 计算维度在保留通用浮点通路的同时叠加高吞吐张量核心。
2. 控制维度靠大寄存器堆与硬件线程束切换自动掩盖延迟，降低入门编程门槛。
3. 存储维度采用混合缓存加显式共享内存，并通过 TMA 向显式异步数据流趋同。
4. 互连维度以 NVLink、NVSwitch 与铜背板超节点支撑多卡统一通信域。

若彻底舍弃硬件线程束调度与透明缓存，将全部晶体管押注超大脉动阵列与编译期静态排程，便走向下一小节的 Google TPU。
