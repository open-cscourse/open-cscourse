"""性能指标、扩展性定律、排队尾延迟与有效带宽核算教学模型。"""
import math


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


def amdahl_speedup(p, f):
    """固定负载下可并行比例为 f 时 p 个处理器的阿姆达尔加速比。"""
    return 1.0 / ((1.0 - f) + f / p)


def hill_marty_asymmetric_speedup(f, total_bce, big_bce, gamma=0.5):
    """固定芯片面积预算下单个大核加若干小核的异构多核阿姆达尔加速比。"""
    big_perf = big_bce ** gamma
    small_cores = total_bce - big_bce
    serial_term = (1.0 - f) / big_perf
    parallel_term = f / (big_perf + small_cores)
    return 1.0 / (serial_term + parallel_term)


def gustafson_speedup(p, f_prime):
    """固定运行时间下并行机并行时间占比为 f_prime 时的古斯塔夫森放大加速比。"""
    return (1.0 - f_prime) + p * f_prime


def usl_capacity(p, alpha, beta):
    """冈瑟通用扩展性定律在并发度 p、争用系数 alpha 与一致性系数 beta 下的相对吞吐。"""
    return p / (1.0 + alpha * (p - 1.0) + beta * p * (p - 1.0))


def usl_peak_concurrency(alpha, beta):
    """当一致性系数 beta 大于零时返回通用扩展性定律的理论吞吐峰值并发度。"""
    if beta <= 0.0:
        return float("inf")
    return math.sqrt((1.0 - alpha) / beta)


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


def kingman_wait_time(arrival_rate, service_rate, ca, cs):
    """由金曼公式近似一般 G/G/1 队列在变异系数 ca 与 cs 下的平均排队等待时间。"""
    rho = arrival_rate / service_rate
    if rho >= 1.0:
        raise ValueError("arrival_rate must be strictly less than service_rate")
    mean_service = 1.0 / service_rate
    variability = 0.5 * (ca * ca + cs * cs)
    return (rho / (1.0 - rho)) * variability * mean_service


def bottleneck_asymptotes(demands, concurrency):
    """由各资源服务需求列表计算饱和并发度拐点、吞吐渐近上界与响应时间渐近下界。"""
    d_sum = sum(demands)
    d_max = max(demands)
    n_star = d_sum / d_max
    x_upper = min(concurrency / d_sum, 1.0 / d_max)
    r_lower = max(d_sum, concurrency * d_max)
    return {"n_star": n_star, "x_upper": x_upper, "r_lower": r_lower}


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
