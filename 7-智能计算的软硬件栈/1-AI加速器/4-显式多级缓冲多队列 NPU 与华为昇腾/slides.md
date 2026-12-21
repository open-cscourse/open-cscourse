# 显式多级缓冲多队列 NPU 与华为昇腾

## 达芬奇 AI Core 组织与 910A 到 910B 矩向解耦

<!-- 大纲 达芬奇核心与配比演进 -->

![](fig/davinci_core.svg){width=78%}

达芬奇核内并列配置 3D Cube、向量与标量单元，共用片上缓冲以避免非矩阵算子迫使中间结果出片。为适配大模型抬升的向量需求，昇腾 910B 将耦合单核拆分为 20 矩阵核加 40 向量核，矩向配比从 128 比 1 收敛至 32 比 1。

## 空间归约三维 Cube 与时间归约脉动阵列权衡

<!-- 大纲 三维空间归约 Cube -->

::: {.并排 left=52%}
![](fig/cube_vs_2d.svg){width=94%}

```c
  for (int m0 = 0; m0 < M_SIM; m0 += S)
    for (int n0 = 0; n0 < N_SIM; n0 += S)
      for (int k0 = 0; k0 < K_SIM; k0 += S) {
        cyc_3d += 1;
        for (int m = m0; m < m0 + S; m++)
          for (int k = k0; k < k0 + S; k++)
            for (int n = n0; n < n0 + S; n++) {
              Y_out[m][n] += X_mat[m][k] * W_mat[k][n];
              macs_3d++;
            }
      }
```
:::

16×16×16 Cube 每拍完成 4096 次 FP16 乘加且零填充排空，微切片耗时由 6016 拍压至 256 拍；但复用倍数仍为边长 16，乘法器与 L0A 供数位宽同步扩大 16 倍（4096 位）。

## 四级显式片上存储与 L0C 累加底线

<!-- 大纲 四级显式存储层次 -->

![](fig/mem_4level.svg){width=78%}

Cube 供数带宽与 HBM 相差两千倍，必须借 L0、L1、32 MB L2 三级显式缓冲逐级消化。256 KB L0C 恰好容纳 256 拍产出（256×256 FP32 块），与 TPU 4 MiB 累加器守住同一条部分和不出片底线。

## 存储转换单元与三队列软件事件同步流水

<!-- 大纲 多队列事件同步 -->

::: {.并排 left=50%}
![](fig/queues_supernode.svg){width=94%}

```c
    for (int t = 0; t < n_out_tiles; t++) {
      for (int k = 0; k < n_k_steps; k++) {
        mte_t += T_MTE_IN;
        long long c_start = (cube_t > mte_t) ? cube_t : mte_t;
        cube_t = c_start + T_CUBE;
      }
      long long v_start = (vec_t > cube_t) ? vec_t : cube_t;
      vec_t = v_start + T_VEC;
      long long o_start = (out_t > vec_t) ? out_t : vec_t;
      out_t = o_start + T_MTE_OUT;
    }
```
:::

MTE 在搬运途中随路完成转置与重排。软件事件同步将 MTE、Cube 与 Vector 重叠执行，使线性叠加 ReLU 耗时由 2368 拍降至 1096 拍（加速 2.16 倍），利用率升至 93.4%。

## 寒武纪 MLU 同类对照与 CloudMatrix 超节点

<!-- 大纲 同类对照与超节点 -->

| 对照对象 | 同类架构与系统级核心特征 | 与华为昇腾及 NVL72 的关系 |
|---|---|---|
| 寒武纪 MLU | 单核含 ALU/VFU/TFU 与两条 DMA 队列，4 核配共享便笺与存储核成簇 | 同属显式片上存储加多队列异步 NPU 路线 |
| 华为 CloudMatrix | 数百颗昇腾芯片跨十余机柜，超出铜缆距离全面改用光互连 | 与 NVL72 机架铜背板共筑超大单域高带宽 |

从单核到核簇再到跨机柜全光超节点，所有层次设计都在回答同一个问题，即如何在片内与多卡边界把数据复用留住。

## 显式多级缓冲多队列路线的四维权衡总结

1. 计算维度以空间归约 3D Cube 消除填充排空，并通过核型解耦灵活调整矩向配比。
2. 存储维度以四级显式独立地址空间与随路转换 MTE 跨越两千倍带宽鸿沟。
3. 控制维度由标量派发多队列配软件事件同步，省去多线程面积但抬高流水编排门槛。
4. 互连维度以跨机柜光互连超节点突破单机架物理边界。

下一小节将把三类硬件的控制权归属投影至软件层，横向对照 CUDA、XLA/Pallas 与 Ascend C/BANG C。
