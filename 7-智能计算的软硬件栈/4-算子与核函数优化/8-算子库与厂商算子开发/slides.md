# 算子库与厂商算子开发

## 工业级算子库三层解耦与多后端插件

<!-- 大纲 算子库分层调度与工程验证 -->

![](fig/oplib_layers.svg){width=64%}

- 顶层描述符契约收拢张量形状、步长与融合属性，中层按对齐与工作区预算执行启发式剪枝并维护主机形状测速缓存与磁盘即时编译二进制缓存。
- 底层依托 CUTLASS、Catlass 或 FlagGems 实例化零分支参数化微内核，芯片厂商借 `PrivateUse1` 动态共享库插件（如 `torch_npu`）零侵入接入上层框架。

## 两阶段外部临时工作区无状态借用协议

![](fig/workspace_protocol.svg){width=64%}

- 核函数发射路径严禁私自调用 `cudaMalloc` 或 `aclrtMalloc` 等驱动接口，以免全局互斥锁排空异步流、破坏框架块状缓存显存池预算并导致静态计算图捕获失效。
- 调用方在阶段一传入描述符与预算上限查询所需字节数，从框架缓存显存池通过指针偏移零同步切出临时空间，再于阶段二携工作区指针无状态异步下发微内核。

## 工作区预算约束下的引擎剪枝与形状缓存

::: {.并排 left=55%}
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

- 形状缓存键同时纳入问题维度元组与 `workspace_limit_bytes` 上限，避免不同显存压力下发生错误复用。
- 对 $64 \times 64 \times 2048$ 半精度矩阵乘，128 KiB 预算下自动命中需借用 64 KiB 临时空间的 4 路 Split-K 引擎（0.19 ms），0 字节预算下平稳退回标准分块引擎（0.42 ms）。
:::

## 自定义算子框架接入与五级工程验证阶梯

![](fig/custom_op_verify.svg){width=64%}

- 自定义算子须声明读写原地修改契约并配套零显存形状推导元函数，注册设备键多后端分派包装函数，并在反向求导中仅保存 `logsumexp` 等极小统计摘要供片上重算。
- 生产入库须逐级通过高精度黄金参考双容差核验、奇素数尾块与非连续跨步压力测试、双精度有限差分梯度校验、千次迭代显存零泄漏与图捕获测试以及整网百步收敛对齐。

## 混合精度双容差核验准则与实现

::: {.并排 left=55%}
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

- 低精度并行归约改变了浮点加法结合次序，须对照上转至 FP64 或 FP32 的黄金参考逐元素校验 $|u - v| \le \text{atol} + \text{rtol} \cdot |v|$。
- 绝对容差 $\text{atol}$ 覆盖零值附近的正常舍入噪底，相对容差 $\text{rtol}$ 按幅值比例适配大数值尾数间隔，并同步强制拦截任何 `NaN` 与 `Inf` 异常值。
:::

## 昇腾芯片异构分工与核内并行指令队列

<!-- 大纲 达芬奇显式存储与队列抽象 -->

![](fig/davinci_aicore.svg){width=64%}

- 昇腾芯片上由 AI Core 张量核心阵列承载九成五以上的稠密矩阵与向量主力负载，由设备侧通用 Arm 核 AI CPU 就近处理动态分支与不规则索引，免除 PCIe 主机往返拷贝。
- 单个 AI Core 内由单个 Scalar 标量单元顺序取指并超前向 $16^3$ Cube 矩阵队列、宽 SIMD Vector 向量队列与异步 DMA MTE 搬运转换队列派发并行任务。

## 显式片上存储层次与逻辑位置映射

![](fig/ascendc_mem.svg){width=64%}

- Ascend C 用 `GlobalTensor` 封装核外全局存储（仅可经 MTE 访问），用遵循 32 字节最小物理块对齐的 `LocalTensor` 封装核内四级便笺式片上高速缓冲。
- 逻辑位置 `VECIN`、`VECCALC`、`VECOUT` 映射于统一缓冲 UB，矩阵通路 `A1`/`B1`、`A2`/`B2`、`CO1` 映射于 L1、L0A/L0B 与 L0C，由 `TPipe` 与 `TQue` 静态切分槽位。

## 32 字节对齐多核切分与四步队列原语

<!-- 大纲 多核切分、双缓冲流水与孪生调试 -->

![](fig/spmd_tiling_tque.svg){width=64%}

- CPU 主机端在下发前按 32 字节（16 个 FP16 元素）对齐块为单位预计算 `TilingData`，将总长 1005 切分为前 3 核各 256 元素整块对齐，非对齐尾块 109 隔离至 3 号尾核末轮循环。
- 核内流水阶段依次调用 `AllocTensor`、`EnQue`、`DeQue`、`FreeTensor`，编译器据此自动补齐 MTE2、Vector 与 MTE3 队列之间的底层硬件事件同步指令。

## 主机端对齐切分与容量受限队列封装

::: {.并排 left=55%}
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

主机端集中完成除法与取模切分以减轻数十个 AI Core 标量单元负担，核内 `TQue` 用固定深度 `buffer_num` 的空闲槽池严格约束片上统一缓冲生命周期。

## 单缓冲停顿与乒乓双缓冲重叠时序

![](fig/pingpong_gantt.svg){width=64%}

- 单缓冲（`BUFFER_NUM` 为 1）下唯一输入槽被计算阶段占用，迫使 MTE2 搬入每隔一拍停顿等待释放，处理 $K$ 个耗时 $t$ 的均衡分块共需 $(2K + 1)t$。
- 乒乓双缓冲（`BUFFER_NUM` 为 2）无需改动循环代码即可由槽 A 与槽 B 交替周转，使搬入、计算、搬出三队列稳态满载重叠，总耗时压缩至 $(K + 2)t$（6 块耗时由 130 拍降至 80 拍）。

## 三级流水执行循环与孪生调试收束

::: {.并排 left=55%}
```python
        # 第一阶段搬入，申请空闲片上缓冲并由 MTE2 从全局存储搬入分块
        lx = vec_in_x.alloc_tensor()
        ly = vec_in_y.alloc_tensor()
        lx[:cur_len] = x_gm[cur_off : cur_off + cur_len]
        ly[:cur_len] = y_gm[cur_off : cur_off + cur_len]
        vec_in_x.en_que(lx)
        vec_in_y.en_que(ly)
```

- 同一份核函数源码先在 CPU 主机孪生模拟域挂载 GDB 与越界检查，秒级捕获尾块越界、32 字节失对齐与漏调 `FreeTensor` 引发的缓冲池死锁。
- 功能与精度达标后编译部署至 NPU 板卡，借 Ascend Profiler 指令甘特图定位流水线气泡与带宽瓶颈，收束第 7 章单机软硬件全栈并迈向第 8 章分布式训练与推理系统。
:::
