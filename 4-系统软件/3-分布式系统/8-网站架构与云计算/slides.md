# 网站架构与云计算

## 本节逻辑脉络与核心系统问题

<!-- 大纲 网站横向扩展与大规模缓存 -->

![](fig/roadmap.svg){width=72%}

围绕高扇出长尾延迟、分布式缓存一致性与万台机房多租户弹性利用率三大挑战，本节自顶向下贯通在线网站架构、缓存治理、仓库级云底座、容器编排与无服务器计算。

## 多层无状态横向扩展与扇出尾延迟对冲

![](fig/scaleout_tail.svg){width=58%}

应用层外置会话实现无状态水平扩容；$m$ 路并行扇出将单机长尾概率 $p$ 放大为 $1 - (1 - p)^m$，在单节点 `p95` 阈值处补发幂等对冲请求仅增约 `5.1%` 负载即可截断长尾。

## 大规模旁路缓存租约与有界负载一致性哈希

![](fig/cache_leases.svg){width=58%}

`64` 位单调租约令牌结合冷却期单飞同时消除并发旧值回填与热点失效惊群；空值负缓存拦截穿透，有界负载一致性哈希按 $(1 + \epsilon)$ 上界顺时针溢出热点以防范分片雪崩。

## 扇出对冲请求与租约旁路缓存核心实现

::: {.并排 left=48%}
```python
def fanout_tail_prob(single_tail_p, fanout_m):
    """计算 m 个独立并行子请求中至少一个撞上单节点长尾（概率 p）的端到端概率。"""
    return 1.0 - ((1.0 - single_tail_p) ** fanout_m)
```

```python
    def set_with_lease(self, key, value, token, now, ttl_sec=60.0):
        """仅当租约令牌仍有效且匹配时才允许写回缓存，拦截陈旧读回填与穿透。"""
        active = self.leases.get(key)
        if active is None or active[0] != token:
            return "STALE_REJECTED"
        del self.leases[key]
        val = NULL_SENTINEL if value is None else value
        self.store[key] = (val, now + ttl_sec)
        return "STORED"

    def invalidate(self, key):
        """数据库更新后删除缓存键并同步作废在途租约，封堵并发旧值回填。"""
        self.store.pop(key, None)
        self.leases.pop(key, None)
```
:::

百路扇出令单机 `1%` 长尾放大至 `63.4%`；数据库更新调用 `invalidate` 时同步清除待决租约，使迟到读者的脏写回填被确定性拦截。

## 仓库级计算机能效结构与微虚拟机硬隔离底座

<!-- 大纲 仓库级计算机与容器编排 -->

![](fig/wsc_microvm.svg){width=58%}

仓库级计算机借脊叶网池化解耦硬件并将电能使用效率压向 `1.10`；AWS Nitro 用专用 DPU 板卡卸载网络存储虚拟化，Firecracker 微虚拟机以低于 `5 MiB` 内存和 `125 ms` 启动兼顾硬隔离与高密度。

## 容器编排声明式调谐与在线离线 QoS 混部

![](fig/k8s_serverless.svg){width=58%}

Kubernetes 控制器按水平触发循环比对 `etcd` 中的期望状态与节点实际状态；单机按 `requests` 配额保底在线服务，容许零配额 `BestEffort` 离线任务借用闲置内存并在超压时最先被驱逐。

## 单机在线离线超卖准入与分级内存驱逐实现

::: {.并排 left=50%}
```python
    def admit(self, name, qos, cpu_req, mem_req, cpu_use, mem_use):
        """准入阶段仅核对已承诺 Requests 总和是否超出物理容量（BestEffort 为 0）。"""
        req_cpu = sum(p["cpu_req"] for p in self.pods.values()) + cpu_req
        req_mem = sum(p["mem_req"] for p in self.pods.values()) + mem_req
        if req_cpu > self.cpu_cap or req_mem > self.mem_cap:
            return False
        self.pods[name] = {
            "qos": qos,
            "cpu_req": cpu_req,
            "mem_req": mem_req,
            "cpu_use": cpu_use,
            "mem_use": mem_use,
        }
        return True
```

```python
    def enforce_memory_pressure(self):
        """当实际内存占用超限时，按 BestEffort -> Burstable -> Guaranteed 顺序驱逐。"""
        evicted = []
        while sum(p["mem_use"] for p in self.pods.values()) > self.mem_cap:
            victim = min(
                self.pods.items(),
                key=lambda kv: (QOS_RANK[kv[1]["qos"]], -(kv[1]["mem_use"] - kv[1]["mem_req"])),
            )[0]
            evicted.append(victim)
            del self.pods[victim]
        return evicted
```
:::

分离请求配额与实际占用可将机房内存利用率从 `40.6%` 推升至 `78.1%`，波峰内存超压时精准驱逐离线批任务以守护在线核心业务。

## 无服务器计算快照恢复与保活池仿真实现

<!-- 大纲 无服务器计算与云栈选型 -->

```python
        if idle_pool:
            free_since = idle_pool.pop()
            instance_sec += (t - free_since) + exec_sec
            latencies_ms.append(warm_ms + exec_sec * 1000.0)
            idle_pool.append(t + exec_sec)
        else:
            cold_starts += 1
            init_sec = cold_ms / 1000.0
            instance_sec += init_sec + exec_sec
            latencies_ms.append(cold_ms + exec_sec * 1000.0)
            idle_pool.append(t + init_sec + exec_sec)
```

保活热池将波内后续请求加速至 `2 ms` 复用并在静默超时后自动缩容至零；配合 `28 ms` 微虚拟机内存快照按需恢复，仅消耗常驻虚拟机 `6.6%` 的实例秒即可将 `p99` 压至 `78.0 ms`。

## 云计算执行抽象与分布式架构选型对照

| 云端层次与执行范式 | 隔离边界与冷启动量级 | 状态管理与弹性计费粒度 | 典型系统与适用工作负载 |
|---|---|---|---|
| 多层无状态接入与缓存 | 网关限流配租约内存缓存 | 会话外置；拦截九成以上读请求 | `Maglev`、`Envoy`、`Memcached`、`TAO` |
| 硬件卸载弹性虚拟机（IaaS） | 独立内核配 DPU 卸载，秒级启动 | 可挂云块盘长驻状态；按秒或小时计费 | `AWS Nitro EC2`，长驻数据库与异构环境 |
| 声明式编排容器组（K8s） | 共享内核或微虚拟机，毫秒至秒级 | `Pod/CNI/CSI`；在离线混部高利用率 | `Borg`、`Kubernetes`，常驻微服务与批作业 |
| 事件驱动无服务器（FaaS） | `Firecracker` 快照恢复，十毫秒级 | 算力状态分离靠 `BaaS`；毫秒级缩至零 | `AWS Lambda`，突发间歇事件与弹性流水线 |

从接入网关直至无服务器云底座演进完毕后，第 4.3.9 节将转向广域去中心化环境，探讨对等网络系统与分布式操作系统。
