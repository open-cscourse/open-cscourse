# 算子库与厂商算子开发

## 本节逻辑脉络与核心问题

<!-- 大纲 算子库架构与四级工程验证 -->

![](fig/roadmap.svg){width=72%}

单个核函数原型难以直接应对动态形状负载与异构专用加速器交付。本节依次剖析算子库分层与工作区协议、自定义算子四级工程验证、昇腾 Ascend C 显式存储抽象以及三级流水双缓冲与孪生调试。

## 工业级算子库分层与两阶段工作区协议

![](fig/oplib_arch.svg){width=72%}

算子库拆分为对外描述符契约层、启发式与实测缓存层及参数化微内核层；核函数严禁私自调用驱动分配显存，统一借阶段一查询字节、框架缓存显存池零同步切分、阶段二无状态异步下发完成交互。

## 多引擎工作区过滤与形状测速缓存

```python
    for eng in engines:
        # 校验硬件对齐约束与外部临时工作区显存上限
        if K % eng["align_k"] != 0 or N % eng["align_n"] != 0:
            continue
        ws_bytes = (eng["split_k"] * M * N * 4) if eng["split_k"] > 1 else 0
        if ws_bytes > workspace_limit_bytes:
            continue
        est_ms = eng["cost_fn"](M, N, K, elem_bytes)
        if best is None or est_ms < best["ms"]:
            best = {"name": eng["name"], "ws": ws_bytes, "ms": est_ms}
    if best is None:
        raise RuntimeError("没有满足当前对齐约束与工作区显存上限的可用微内核引擎")
    tuning_cache[cache_key] = best
```

调度器联合形状特征与工作区上限检索缓存；显存充裕时启用需额外缓冲区的 `Split-K` 引擎，零工作区预算下自动退回标准分块引擎。

## 自定义算子框架接入与四级工程验证

![](fig/verify_ladder.svg){width=71%}

自定义算子借助模式声明与元函数、设备键分派表及自动微分反向绑定接入框架；生产入库须依次通过单算子双容差核验、边角形状与非连续视图压力测试、有限差分反向核验及整网训练收敛对齐。

## 混合精度双容差核验准则与实现

```python
    atol, rtol = DTYPE_TOLERANCES[dtype]
    outliers = 0
    max_abs_err = 0.0
    for u, v in zip(cand_out, ref_fp64):
        if math.isnan(u) or math.isinf(u):
            return {"passed": False, "reason": "non_finite", "max_abs_err": math.inf}
        diff = abs(u - v)
        if diff > max_abs_err:
            max_abs_err = diff
        if diff > atol + rtol * abs(v):
            outliers += 1
```

低精度核函数以高精度结果为基准逐元素校验 $|u - v| \le \text{atol} + \text{rtol} \cdot |v|$，由 $\text{atol}$ 容纳零附近噪底，由 $\text{rtol}$ 适配大数值尾数间隔，并拦截非有限值。

## 达芬奇显式存储层次与逻辑位置映射

<!-- 大纲 达芬奇显式存储与队列抽象 -->

![](fig/ascendc_mem.svg){width=68%}

达芬奇 AI Core 内置并行推进的 Cube、Vector、Scalar 与 MTE 队列；Ascend C 用 `GlobalTensor` 与 `LocalTensor` 区分片外与片上空间，借 `TPosition` 解耦逻辑阶段并由 `TPipe` 与 `TQue` 托管双缓冲槽位。

## 对齐多核切分与容量受限队列封装

<!-- 大纲 三级流水双缓冲与孪生调试 -->

::: {.并排 left=50%}
```python
def compute_spmd_tiling(total_elements, num_cores, ub_tile_cap, elem_bytes=2, align_bytes=32):
    """在 CPU 主机端计算满足统一缓冲字节对齐约束的多核切分与单核分块循环参数。"""
    align_elems = align_bytes // elem_bytes
    aligned_tile = (ub_tile_cap // align_elems) * align_elems
    total_blocks = math.ceil(total_elements / align_elems)
    base_blocks = total_blocks // num_cores
    extra_cores = total_blocks % num_cores
```

```python
class TQue:
    """模拟 Ascend C 中绑定特定逻辑存储位置且容量固定为 buffer_num 的片上缓冲队列。"""

    def __init__(self, position, buffer_num, tile_cap):
        self.position = position
        self.buffer_num = buffer_num
        self.tile_cap = tile_cap
        self.free_pool = deque([0.0] * tile_cap for _ in range(buffer_num))
        self.ready_fifo = deque()
```
:::

主机端以 32 字节物理块为单位计算多核 SPMD 切分参数；核内 `TQue` 将固定 `buffer_num` 个片上物理槽位与先进先出就绪队列绑定。

## 四步队列原语与乒乓双缓冲重叠时序

![](fig/pingpong_gantt.svg){width=71%}

`AllocTensor`、`EnQue`、`DeQue`、`FreeTensor` 将缓冲复用与跨队列事件等待合二为一；`BUFFER_NUM` 设为 `2` 时双槽交替周转，使搬入、计算、搬出三单元稳态满载重叠。

## 三级流水执行循环与孪生调试闭环

::: {.并排 left=50%}
```python
        # 第一阶段搬入，申请空闲片上缓冲并由 MTE2 从全局存储搬入分块
        lx = vec_in_x.alloc_tensor()
        ly = vec_in_y.alloc_tensor()
        lx[:cur_len] = x_gm[cur_off : cur_off + cur_len]
        ly[:cur_len] = y_gm[cur_off : cur_off + cur_len]
        vec_in_x.en_que(lx)
        vec_in_y.en_que(ly)
```

```python
        # 第二阶段计算，从输入队列出队就绪分块，计算完成后立即归还输入缓冲
        rx = vec_in_x.de_que()
        ry = vec_in_y.de_que()
        lz = vec_out_z.alloc_tensor()
        for i in range(cur_len):
            lz[i] = alpha * rx[i] + ry[i]
        vec_out_z.en_que(lz)
        vec_in_x.free_tensor(rx)
        vec_in_y.free_tensor(ry)
```
:::

同一份源码先在 CPU 主机孪生模拟下用 GDB 秒级拦截越界、失对齐与死锁，再上 NPU 板卡剖析指令甘特图消除流水气泡，收束第 7 章单机全栈并迈向第 8 章分布式系统。
