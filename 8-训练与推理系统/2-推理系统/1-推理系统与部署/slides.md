# 推理系统与部署

## 离线训练与在线推理服务的目标反转

<!-- 大纲 尾延迟约束与云边端谱系 -->

![](fig/train_vs_serve.svg){width=64%}

在 H100 SXM 80 GB（平衡点 295 FLOP/B）上，单请求执行令计算核心闲置，强行攒大批次又会突破 P99 服务等级目标（SLO）。推理系统以时限内成功返回的每秒有效吞吐（Goodput）与百万次有效请求成本为核心标尺。

## 训练期与推理期的物理资源账本对照

| 对照维度 | 离线模型训练 | 在线推理服务 |
|---|---|---|
| 计算图构成 | 前向 + 反向 + 优化器更新 | 仅前向传播，权重只读 |
| 流量与批尺寸 | 离线满载预取，大批次 | 泊松随机突发，受尾延迟限制 |
| 激活显存开销 | 跨前向反向保留全部层激活 | 静态图仅需双缓冲常数轮换 |
| 数值精度策略 | 混合高精度防梯度发散 | INT8 或 INT4 缩减访存搬运 |

卸除反向求导与参数更新后，推理系统收获了激活显存常数化、静态子图离线折叠与低比特量化三项结构红利。服务每天数亿次的重复调用，使离线阶段投入数分钟重度编译优化的成本可被彻底摊薄。

## 云边端三级部署预算与置信度级联分流

![](fig/cloud_edge_device.svg){width=64%}

云端算力充沛却受制于广域网往返时延与隐私红线，端侧零网络依赖却受限于 3 到 8 W 散热包络与动态电压频率调整（DVFS）降频。端云级联利用端侧轻量模型就地拦截高置信简单请求，仅将疑难样本上送云端精算。

## 端云级联分流的延迟与算力收益核算

::: {.并排 left=58%}
```python
def evaluate_cascade(
    forward_ratio: float, cfg: CascadeConfig = CascadeConfig()
) -> dict[str, float]:
    if not (0.0 <= forward_ratio <= 1.0):
        raise ValueError("forward_ratio must be in [0, 1]")
    local_ratio = 1.0 - forward_ratio
    remote_ms = cfg.wan_rtt_ms + cfg.cloud_ms
    avg_ms = cfg.device_ms + forward_ratio * remote_ms
    p99_ms = cfg.device_ms if forward_ratio < 0.01 else cfg.device_ms + remote_ms
    acc = local_ratio * cfg.device_easy_acc + forward_ratio * cfg.cloud_acc
    return {
        "avg_ms": avg_ms, "p99_ms": p99_ms,
        "cloud_qps_saving": local_ratio, "accuracy": acc,
    }
```

全量上云每条请求均需付出 38.0 ms 广域网往返与 11.5 ms 云端执行，平均延迟达 49.5 ms。当门控本地拦截 80% 常规请求时，综合准确率维持 97.12%，均摊延迟降至 14.4 ms 并节省 80% 云端算力。
:::

## 静态图推理引擎的离线编译与运行时复用

<!-- 大纲 静态图推理引擎流水线 -->

![](fig/static_engine_pipeline.svg){width=64%}

静态图引擎在离线构建期依次完成常量折叠、算子纵向融合、INT8 校准调优及生命周期区间着色静态内存池规划。在线运行期通过预分配工作区内的乒乓覆写实现零动态内存申请，显著压低片外访存与调度抖动。

## 跨平台推理引擎的图划分时机与硬件契约

| 代表引擎 | 图划分与编译时机 | 硬件后端接入契约 |
|---|---|---|
| TensorRT | 离线构建期整图编译为 `.plan` | 自定义算子插件 `IPluginV3` |
| ONNX Runtime | 会话初始化期按优先级切分子图 | 执行提供者（EP）能力声明接口 |
| LiteRT | 编译期插件或运行期解释器委托 | FlatBuffer 零拷贝与分发插件 |
| ExecuTorch | 导出期提前分区嵌入 `.pte` 字节码 | 提前分区器与极简后端执行接口 |

运行时借助多条硬件流使主机到设备拷贝、核函数计算与结果回传相互重叠，提升小批量并发利用率。异构子图划分时必须严防零散不支持算子回退至 CPU 引发碎切现象，避免跨设备拷贝抵消加速收益。

## 静态图定长推理与自回归动态生成的分野

![](fig/static_vs_autoregressive.svg){width=64%}

视觉与推荐网络输入形状固定或归入有限分桶，单次前向跑完即释放 $O(1)$ 缓冲区，离线重度编译一次定型的投资回报极高。而 80 亿参数 GQA 模型生成时形状逐词元递增且每词元新增 128 KiB 键值缓存，迫使架构转向分页缓存与连续批处理。

## 泊松突发排队与三种攒批策略时间线

<!-- 大纲 在线排队与动态批处理 -->

![](fig/dynamic_batch_timeline.svg){width=64%}

受利特尔定律与泊松突发性制约，逐请求串行在利用率逼近 90% 时排队恶化，满足 25 ms SLO 的有效吞吐上限仅 150.6 QPS。固定攒满 16 条发车虽能扛住洪峰，却在 50 QPS 低谷期因苦等后续请求导致 P99 高达 447.75 ms。

## 双条件触发动态批处理核心调度逻辑

::: {.并排 left=58%}
```python
def collect_next_batch(
    arrivals_ms: list[float], idx: int, gpu_free_ms: float, policy: BatchPolicy
) -> tuple[int, float]:
    deadline = arrivals_ms[idx] + policy.max_wait_ms
    trigger_ms = max(gpu_free_ms, deadline)
    limit = min(len(arrivals_ms), idx + policy.max_batch_size)
    end = idx + 1
    while end < limit and (
        (end - idx) < policy.min_batch_size or arrivals_ms[end] <= trigger_ms
    ):
        end += 1
    last_arr = arrivals_ms[end - 1]
    full = (end - idx) >= policy.max_batch_size or math.isinf(policy.max_wait_ms)
    return end, (last_arr if full else max(last_arr, deadline))
```

调度器在队首入队时启动 `max_wait_ms` 倒计时，只要样本数触达 `max_batch_size` 或超时截止期到达即刻发车。该机制在稀疏流量下退化为微延迟小批次，在洪峰下则利用上一批执行窗口自然聚拢出高效大批次。
:::

## 有效吞吐与 P99 尾延迟帕累托前沿

![](fig/goodput_pareto.svg){width=60%}

仿真表明，`max_batch_size = 32` 配 `max_wait_ms = 5.0` 可在严守 P99 小于或等于 25 ms 的前提下将单卡峰值有效吞吐推至 2584.4 QPS，达串行基准的 17.2 倍。若将窗口盲目放大至 16 ms，等待与执行耗时叠加击穿 SLO，反令有效吞吐跌回 996.2 QPS。

## 多模型显存内编排与金丝雀灰度拓扑

![](fig/serving_canary_arch.svg){width=64%}

生产服务框架利用二进制 gRPC 或同机共享内存进程间通信（IPC）削减张量传输开销，并通过显存内有向无环图（DAG）编排免除串联模型的多跳往返。新实例必须先用假数据完成热身预推理再放行就绪探针，防止冷启动初始化拖垮首波流量。

## 静默质量退化治理与无中断原子回滚

| 运维防线 | 核心控制信号 | 工程执行动作 |
|---|---|---|
| 账龄准入限流 | 已等待时长超剩余 SLO 预算 | 快速失败或降级，杜绝算力空耗 |
| 先导弹性扩缩 | 队列深度与每秒到达请求率 | 先于利用率饱和提前拉起新副本 |
| 金丝雀灰度 | 用户 ID 一致性哈希分流 5% | 比对新旧版输出分布漂移与延迟 |
| 原子无损回滚 | 监测到输出退化或 P99 越界 | 确认旧版就绪 -> 切流 -> 排空卸载 |

校准失配或线上数据漂移常表现为返回 HTTP 200 却输出异常的静默故障，必须依赖灰度分布监控及时捕获。严格执行“先就绪、再切流、后卸载”的原子回滚时序，才能在快速止损的同时彻底消除实例真空期。
