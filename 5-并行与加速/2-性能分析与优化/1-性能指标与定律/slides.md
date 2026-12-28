# 性能指标与定律

## 本节逻辑脉络与核心问题

<!-- 大纲 性能指标与跨层级延迟阶梯 -->

![](fig/roadmap.svg){width=74%}

硬件标称峰值与实测耗时之间横亘着尾延迟、串行争用、排队拥塞与协议放大，本节依次建立度量准则、扩展性三定律、利特尔排队模型与有效带宽方程。

## 延迟分位数、吞吐率与基准机选择悖论

```python
def summarize_metrics(times_s, ref_times_s, work_units=None):
    """计算耗时算术平均、速率调和平均与归一化加速比几何平均。"""
    k = len(times_s)
    arith_time = sum(times_s) / k
    if work_units is None:
        work_units = [1.0] * k
    rates = [w / t for w, t in zip(work_units, times_s)]
    harm_rate = sum(work_units) / sum(w / r for w, r in zip(work_units, rates))
    speedups = [t_ref / t for t_ref, t in zip(ref_times_s, times_s)]
    geom_speedup = math.exp(sum(math.log(s) for s in speedups) / k)
    arith_speedup = sum(speedups) / k
    return {"arith_time": arith_time, "harm_rate": harm_rate,
            "geom_speedup": geom_speedup, "arith_speedup": arith_speedup}
```

在线扇出系统须监控 `p99` 等高分位尾延迟；跨负载汇总原始耗时用算术平均，汇总速率用调和平均，汇总归一化无量纲加速比须用几何平均以消除基准机悖论。

## 现代计算机与数据中心的延迟量级阶梯

![](fig/latency_hierarchy.svg){width=73%}

将单时钟周期放大为一秒后，片上缓存在一分钟内，本地主存达四分钟，同机架 RDMA（1.7 小时）已快于本地 NVMe 固态盘（20.8 小时），跨洋光纤则长达十四年。

## 阿姆达尔定律、古斯塔夫森定律与通用扩展性定律

<!-- 大纲 并行与异构系统的扩展性定律 -->

![](fig/scalability_laws.svg){width=74%}

固定规模强扩展受串行占比 $1 - f$ 封顶，固定时间弱扩展随处理器数线性增长；冈瑟通用扩展性定律计入一致性二次串扰 $\beta$，揭示吞吐越过临界点后的倒退回落。

## 异构多核加速比与通用扩展性倒退峰值核算

::: {.并排 left=50%}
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
def usl_capacity(p, alpha, beta):
    """冈瑟通用扩展性定律在并发度 p、争用系数 alpha 与一致性系数 beta 下的相对吞吐。"""
    return p / (1.0 + alpha * (p - 1.0) + beta * p * (p - 1.0))


def usl_peak_concurrency(alpha, beta):
    """当一致性系数 beta 大于零时返回通用扩展性定律的理论吞吐峰值并发度。"""
    if beta <= 0.0:
        return float("inf")
    return math.sqrt((1.0 - alpha) / beta)
```
:::

固定芯片面积下以单大核攻坚串行段、多小核协同并行段可突破同构芯片上限；当一致性系数 $\beta > 0$ 时，吞吐在 $P^* = \sqrt{(1 - \alpha)/\beta}$ 处触顶。

## 利特尔定律在途字节与排队尾延迟拐点

<!-- 大纲 利特尔定律与排队尾延迟 -->

![](fig/little_queue.svg){width=74%}

利特尔定律 $L = \lambda W$ 要求维持 $B_{\text{flight}} = \text{BW} \times \text{RTT}$ 在途字节才能填满内存或网络管道；排队系统利用率越过八成后尾延迟呈曲棍球棒式非线性飙升。

## 硬件管道在途并发与金曼排队等待时间计算

::: {.并排 left=50%}
```python
def required_bytes_in_flight(bandwidth_gbps, rtt_ns):
    """由利特尔定律计算填满给定带宽（GB/s）与往返延迟（ns）管道所需的在途字节数。"""
    return bandwidth_gbps * rtt_ns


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
def kingman_wait_time(arrival_rate, service_rate, ca, cs):
    """由金曼公式近似一般 G/G/1 队列在变异系数 ca 与 cs 下的平均排队等待时间。"""
    rho = arrival_rate / service_rate
    if rho >= 1.0:
        raise ValueError("arrival_rate must be strictly less than service_rate")
    mean_service = 1.0 / service_rate
    variability = 0.5 * (ca * ca + cs * cs)
    return (rho / (1.0 - rho)) * variability * mean_service
```
:::

在线服务须预留两至三成利用率裕度以避开 $1 / (1 - \rho)$ 发散区，同时削减请求突发与服务耗时变异系数 $c_a, c_s$ 以压低高分位尾延迟。

## 半带宽消息长度曲线与物理总线流量放大

<!-- 大纲 系统瓶颈分析与有效带宽 -->

![](fig/effective_bw.svg){width=75%}

含启动延迟 $T_0$ 的传输在半带宽长度 $B_{1/2} = T_0 \cdot \text{BW}_{\text{peak}}$ 处仅达五成峰值，达 $9 B_{1/2}$ 方获九成峰值，且缓存行粒度与协议头会进一步放大物理流量。

## 系统瓶颈饱和并发度与有效载荷带宽核算

::: {.并排 left=50%}
```python
def bottleneck_asymptotes(demands, concurrency):
    """由各资源服务需求列表计算饱和并发度拐点、吞吐渐近上界与响应时间渐近下界。"""
    d_sum = sum(demands)
    d_max = max(demands)
    n_star = d_sum / d_max
    x_upper = min(concurrency / d_sum, 1.0 / d_max)
    r_lower = max(d_sum, concurrency * d_max)
    return {"n_star": n_star, "x_upper": x_upper, "r_lower": r_lower}
```

```python
def effective_bandwidth_gbps(payload_bytes, t0_ns, peak_bw_gbps,
                             header_bytes=0, granularity_bytes=1):
    """计入启动延迟、协议包头与最小访问粒度放大后的有效载荷带宽（GB/s）。"""
    aligned = math.ceil(payload_bytes / granularity_bytes) * granularity_bytes
    wire_bytes = aligned + header_bytes
    transfer_ns = t0_ns + wire_bytes / peak_bw_gbps
    return payload_bytes / transfer_ns


def half_bandwidth_bytes(t0_ns, peak_bw_gbps):
    """计算达到峰值带宽一半所需的半带宽消息长度 B_1/2（字节）。"""
    return t0_ns * peak_bw_gbps
```
:::

多部件系统超过饱和拐点 $N^* = D_{\text{sum}} / D_{\max}$ 后仅增排队延迟而不增极限吞吐；合并大批次连续访存是同时摊薄启动开销与粒度放大的核心手段。
