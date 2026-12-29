# 性能指标与定律

## 处理器性能铁律与跨层优化权衡

<!-- 大纲 性能度量标尺与尾延迟 -->

![](fig/cpu_iron_law.svg){width=64%}

单核执行时间等于动态指令数、每指令周期数与时钟周期三因子的乘积。跨层改动常引发因子反向拉扯，优化须核算总乘积净收益。

## 右偏长尾分布与百路扇出尾延迟放大

![](fig/fanout_tail.svg){width=64%}

真实请求耗时呈右偏长尾分布，算术平均值会掩盖尾部慢请求。百路并行扇出同步等待下，单机 P99 阈值违约率被放大至逾六成。

## 三类均值汇总准则与基准机选择悖论

![](fig/means_aggregation.svg){width=64%}

顺序运行原始耗时用算术平均，定工作量处理速率用加权调和平均。无量纲归一化加速比须用几何平均，以消除基准机翻转悖论。

## 多负载耗时速率与归一化加速比聚合核算

::: {.并排 left=55%}
```python
    rates = [w / t for w, t in zip(work_units, times_s)]
    harm_rate = sum(work_units) / sum(w / r for w, r in zip(work_units, rates))
    speedups = [t_ref / t for t_ref, t in zip(ref_times_s, times_s)]
    geom_speedup = math.exp(sum(math.log(s) for s in speedups) / k)
    arith_speedup = sum(speedups) / k
```

```python
def amdahl_speedup(p, f):
    """固定负载下可并行比例为 f 时 p 个处理器的阿姆达尔加速比。"""
    return 1.0 / ((1.0 - f) + f / p)
```
:::

速率误取算术平均会导致吞吐虚高，归一化比值误取算术平均会导致排名翻转。跨九个数量级的延迟阶梯中，同机架 RDMA 已快于本地固态盘。

## 强扩展、弱扩展与通用扩展性倒退曲线

<!-- 大纲 并行扩展性与异构多核定律 -->

![](fig/scalability_laws.svg){width=64%}

阿姆达尔强扩展受串行比例 $1 - f$ 封顶，古斯塔夫森弱扩展随核数线性增长。通用扩展性定律计入一致性串扰 $\beta$，揭示越过峰值后的吞吐倒退。

## 异构多核面积分配与一致性倒退峰值核算

::: {.并排 left=55%}
```python
def hill_marty_asymmetric_speedup(f, total_bce, big_bce, gamma=0.5):
    """固定芯片面积预算下单个大核加若干小核的异构多核阿姆达尔加速比。"""
    big_perf = big_bce ** gamma
    small_cores = total_bce - big_bce
    serial_term = (1.0 - f) / big_perf
    parallel_term = f / (big_perf + small_cores)
    return 1.0 / (serial_term + parallel_term)
```

```python
def usl_peak_concurrency(alpha, beta):
    """当一致性系数 beta 大于零时返回通用扩展性定律的理论吞吐峰值并发度。"""
    if beta <= 0.0:
        return float("inf")
    return math.sqrt((1.0 - alpha) / beta)
```
:::

固定面积下以单大核攻坚串行段、多小核协同并行段可突破同构上限。当 $\beta > 0$ 时，相对吞吐在 $P^* = \sqrt{(1 - \alpha) / \beta}$ 处触顶。

## 流水线延迟吞吐解耦与利特尔定律管道模型

<!-- 大纲 利特尔定律、排队拐点与有效带宽 -->

![](fig/little_pipeline.svg){width=64%}

流水线与批处理通过时间重叠提升总吞吐量，却不缩短单笔往返延迟。填满高带宽内存或网络管道须维持 $B_{\text{flight}} = \text{BW} \times \text{RTT}$ 在途字节。

## 利用率饱和陡升与突发流量排队放大

![](fig/queue_hockey_stick.svg){width=64%}

利用率越过八成后排队系统进入 $1 / (1 - \rho)$ 非线性延迟陡升区。P99 尾延迟与突发流量方差会将平均排队等待时间成倍放大。

## 在途并发控制与重负载排队延迟求解

::: {.并排 left=55%}
```python
def mm1_queue_latency(arrival_rate, service_rate, quantile=0.99):
    """计算 M/M/1 队列的利用率、平均驻留时间与指定分位尾延迟。"""
    rho = arrival_rate / service_rate
    if rho >= 1.0:
        raise ValueError("arrival_rate must be strictly less than service_rate")
    mean_w = 1.0 / (service_rate - arrival_rate)
    quantile_w = -math.log(1.0 - quantile) * mean_w
    return {"rho": rho, "mean_w": mean_w, "quantile_w": quantile_w}
```

```python
def required_bytes_in_flight(bandwidth_gbps, rtt_ns):
    """由利特尔定律计算填满给定带宽（GB/s）与往返延迟（ns）管道所需的在途字节数。"""
    return bandwidth_gbps * rtt_ns
```
:::

低延迟在线服务须预留两至三成利用率裕度以避开饱和发散区。通过流量整形与慢查询隔离压低变异系数，可有效削平高分位尾延迟。

## 半带宽消息长度与总线物理流量放大

![](fig/effective_bw.svg){width=64%}

单次传输在半带宽长度 $B_{1/2}$ 处仅达五成峰值，达 $9 B_{1/2}$ 方获九成峰值。跨缓存行稀疏读取与协议包头校验开销会进一步折损有效带宽。

## 多部件瓶颈饱和拐点与有效载荷带宽核算

::: {.并排 left=55%}
```python
def effective_bandwidth_gbps(payload_bytes, t0_ns, peak_bw_gbps,
                             header_bytes=0, granularity_bytes=1):
    """计入启动延迟、协议包头与最小访问粒度放大后的有效载荷带宽（GB/s）。"""
    aligned = math.ceil(payload_bytes / granularity_bytes) * granularity_bytes
    wire_bytes = aligned + header_bytes
    transfer_ns = t0_ns + wire_bytes / peak_bw_gbps
    return payload_bytes / transfer_ns
```

```python
def half_bandwidth_bytes(t0_ns, peak_bw_gbps):
    """计算达到峰值带宽一半所需的半带宽消息长度 B_1/2（字节）。"""
    return t0_ns * peak_bw_gbps
```
:::

越过饱和拐点 $N^* = D_{\text{sum}} / D_{\max}$ 后加压仅增排队延迟，唯有削减 $D_{\max}$ 才能提吞吐。合并大批次连续传输可同时摊薄启动延迟与粒度放大。
