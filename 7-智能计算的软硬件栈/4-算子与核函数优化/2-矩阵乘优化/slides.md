# 矩阵乘优化

## 朴素矩阵乘访存瓶颈与二维外积分块重用
<!-- 大纲 多级外积分块与分组形态 -->

![](fig/outer_product_reuse.svg){width=64%}

- 朴素单点内积每次乘加重复触发片外显存读取，半精度实际算术强度跌至约 $0.5$ FLOP/Byte。
- 寄存器二维外积微块将端口重用比提至 $2 T_M T_N / (T_M + T_N)$，叠加片上缓存分块后片外流量缩减 $B$ 倍。

## 批量矩阵乘与不等长分组矩阵乘网格映射

![](fig/grouped_gemm_grid.svg){width=64%}

- 共享权重投影经零拷贝展平化归二维矩阵乘，等长独立多头批次则通过三维规整网格单次启动。
- 词元行数 $M_g$ 动态悬殊的混合专家负载展平为一维统一虚拟分块网格，消除零填充与多轮启动气泡。

## 统一虚拟分块网格映射实现

::: {.并排 left=55%}
```python
def grouped_gemm_unified_grid(problems, BM, BN):
    """将多组尺寸不等的矩阵乘展平为单次启动的统一虚拟分块网格并完成计算。"""
    tile_table, outputs = [], []
    for g_idx, (a_g, b_g, m_g, n_g, k_g) in enumerate(problems):
        outputs.append([0.0] * (m_g * n_g))
        for pm in range(math.ceil(m_g / BM)):
            for pn in range(math.ceil(n_g / BN)):
                tile_table.append((g_idx, pm, pn))
    for g_idx, pm, pn in tile_table:
        a_g, b_g, m_g, n_g, k_g = problems[g_idx]
        for r in range(pm * BM, min((pm + 1) * BM, m_g)):
            for c in range(pn * BN, min((pn + 1) * BN, n_g)):
                outputs[g_idx][r * n_g + c] = sum(a_g[r * k_g + k] * b_g[k * n_g + c] for k in range(k_g))
    return outputs, len(tile_table)
```

- 各组专家输出分块数 $\lceil M_g / B_M \rceil \times \lceil N_g / B_N \rceil$ 沿组编号累加为全局前缀和索引表。
- 每个常驻工作块领取一维虚拟块号后通过二分查找反解出组号与组内块坐标，按各组真实边界收尾。
- 热门大专家与冷门小专家的分块无缝拼接在同一计算波次内满载执行。
:::

## 共享内存与私有寄存器双层嵌套分块
<!-- 大纲 双层分块与多级访存协同 -->

![](fig/hierarchical_tiling.svg){width=64%}

- 线程块以 $128$ 位宽向量指令合并加载子块至共享内存，借助按位异或映射消除 $32$ 存储体冲突。
- 私有寄存器常驻外积微块摊薄片上端口带宽，归约毕原地完成尾声融合再经共享内存连续刷回。

## 二级缓存二维分组派发重排

![](fig/l2_tile_swizzle.svg){width=64%}

- 朴素行优先派发 $16$ 个并发块全部挤在单行，单波次需向二级缓存拉取 $1 + 16 = 17$ 条输入分块带。
- 按固定行数重排为 $4 \times 4$ 方块组后单波次仅拉取 $8$ 条输入带，跨块二级缓存输入复用率翻倍。

## 二级缓存分组坐标重排实现

::: {.并排 left=55%}
```python
def l2_grouped_tile_schedule(grid_m, grid_n, group_m):
    """将一维线程块编号重排为按 group_m 行分组的二维输出分块坐标序列。"""
    coords = []
    num_pid_in_group = group_m * grid_n
    for pid in range(grid_m * grid_n):
        group_id = pid // num_pid_in_group
        first_pid_m = group_id * group_m
        group_size_m = min(grid_m - first_pid_m, group_m)
        in_group = pid % num_pid_in_group
        pid_m = first_pid_m + (in_group % group_size_m)
        pid_n = in_group // group_size_m
        coords.append((pid_m, pid_n))
    return coords
```

- 核函数入口仅用十余行整数整除与取模运算，即可将硬件一维块号 `pid` 重映射为二维块组遍历次序。
- `min(grid_m - first_pid_m, group_m)` 自动适配末尾不足 `group_m` 行的非整除网格边界。
- 写回输出分块时配合流式优先淘汰缓存提示符，防止只写一次的输出块驱逐二级缓存中的热输入带。
:::

## 瘦长矩阵归约维切分与流式工作单元均摊
<!-- 大纲 瘦长切分与集群异步流水 -->

![](fig/splitk_streamk.svg){width=64%}

- 外维较小而归约维极大时，Split-K 沿 $K$ 维均匀切分 $P_K$ 段并行累加部分和以填满空闲处理器。
- Stream-K 将全局基本乘加步均摊给 $N_{\text{SM}}$ 个常驻核心，跨核归约边界块数严格不超过 $N_{\text{SM}} - 1$。

## 流式工作单元均摊调度实现

::: {.并排 left=55%}
```python
def stream_k_partition(grid_m, grid_n, k_tiles, num_sms):
    """将全局所有乘加迭代步均匀摊派给常驻处理器，并统计跨处理器共享的边界输出块数。"""
    total_iters = grid_m * grid_n * k_tiles
    base = total_iters // num_sms
    rem = total_iters % num_sms
    assignments = []
    cursor = 0
    tile_owners = {}
    for sm in range(num_sms):
        span = base + (1 if sm < rem else 0)
        start, end = cursor, cursor + span
        assignments.append((start, end))
        for it in range(start, end):
            out_tile = it // k_tiles
            tile_owners.setdefault(out_tile, set()).add(sm)
        cursor = end
    shared_tiles = sum(1 for owners in tile_owners.values() if len(owners) > 1)
    return assignments, shared_tiles
```

- 全局 $G_M G_N K_{\text{tiles}}$ 个等耗时基本乘加步按商与余数精确切分，任意两个核心的工作步数最多相差 $1$ 步。
- 每个核心领取连续迭代区间，仅有横跨在相邻核心交界点上的输出分块才需要跨核部分和归约。
- 彻底消除了任意非规整矩阵尺寸下的波次量化尾块损失。
:::

## 集群级异步多播与线程束角色分化流水

![](fig/async_cluster_gemm.svg){width=64%}

- TMA 绕过寄存器异步搬运多维分块，并经线程块簇分布式共享内存多播将簇内二级缓存带宽减半。
- 生产者释放寄存器转配双消费者计算组，双消费者乒乓交替占用张量核心以隐藏尾声写回延迟。

## 环形多缓冲满空双屏障与奇偶相位翻转协议
<!-- 大纲 异步屏障同步与数值验证 -->

![](fig/ring_barrier_phase.svg){width=64%}

- 满屏障按硬件传输字节归零防未写先读，空屏障按异步张量核读毕报到防未读先覆写。
- 奇偶相位位每圈异或翻转免除清零竞态，配合命名屏障与异步代理栅栏保障跨引擎内存可见。

## 环形队列同步协议的有限状态机校验

::: {.并排 left=55%}
```python
def step_ring_slot(st, op, phase):
    """校验单个环形槽位在一次满空屏障等待或到达事件下的状态与奇偶相位转移。"""
    if op == "wait_empty" and st["mode"] == "EMPTY" and st["empty_p"] != phase:
        st["p_ready"] = True
    elif op == "produce_arrive_full" and st["mode"] == "EMPTY" and st["p_ready"]:
        st.update(mode="FULL", full_p=st["full_p"] ^ 1, p_ready=False)
    elif op == "wait_full" and st["mode"] == "FULL" and st["full_p"] != phase:
        st["c_ready"] = True
    elif op == "consume_arrive_empty" and st["mode"] == "FULL" and st["c_ready"]:
        st.update(mode="EMPTY", empty_p=st["empty_p"] ^ 1, c_ready=False)
    else:
        return False
    return True
```

- 状态机逐拍核验互斥读写、有界在途满槽位数 $0 \le \text{in\_flight} \le S$ 与跨圈奇偶相位匹配三条不变量。
- 自动拦截生产者漏等空屏障、消费者漏等满屏障与回绕漏翻奇偶相位三类潜伏并发缺陷。
- 硬件挂死排错可结合 $S$ 步与 $S + 1$ 步最小回绕对比及 `mbarrier` 状态字字段转储快速收敛根因。
:::

## 混合精度大归约维累加的双精度参考核验

::: {.并排 left=55%}
```python
def verify_gemm_numerical(c_cand, a_vals, b_vals, M, N, K, unit_roundoff, abs_floor=1e-5):
    """以双精度浮点参考积为基准，结合归约维长度 K 校验混合精度矩阵乘的数值误差上界。"""
    c_ref = [sum(float(a_vals[i * K + k]) * float(b_vals[k * N + j]) for k in range(K))
             for i in range(M) for j in range(N)]
    rel_bound = 4.0 * math.sqrt(K) * unit_roundoff
    diff_sq, ref_sq = 0.0, 0.0
    for cand_v, ref_v in zip(c_cand, c_ref):
        if math.isnan(cand_v) or math.isinf(cand_v):
            return {"ok": False, "reason": "nan_or_inf", "rel_frob": float("inf")}
        err = abs(cand_v - ref_v)
        if err > abs_floor + rel_bound * abs(ref_v):
            return {"ok": False, "reason": "elem_exceeded", "rel_frob": float("inf")}
        diff_sq, ref_sq = diff_sq + err * err, ref_sq + ref_v * ref_v
    rel_frob = math.sqrt(diff_sq) / max(math.sqrt(ref_sq), 1e-12)
    return {"ok": rel_frob <= rel_bound, "reason": "ok", "rel_frob": rel_frob}
```

- 将实际传入核函数的量化数据精确上转为 FP64 计算参考真值，消除参考基准自身的低精度舍入污染。
- 采用零均值且方差按 $1 / \sqrt{K}$ 缩放的正负均衡分布、激活离群值与非整除素数边角尺寸构造测试集。
- 依据 $\mathcal{O}(\sqrt{K} u)$ 概率误差标度律联合检验无非数与无穷大、逐元素混合容差及相对弗罗贝尼乌斯范数。
:::
