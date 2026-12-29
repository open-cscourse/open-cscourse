# 网站架构与云计算

## 双级负载均衡与无状态横向扩展
<!-- 大纲 横向扩展、缓存与异步削峰 -->

![](fig/lb_scaleout.svg){width=64%}

业务层外置全部会话状态后，任意实例等价可替并支持秒级水平扩缩容。外部流量经就近解析、四层五元组哈希包转发与七层网关卸载平滑进入实例池。

## 扇出尾延迟对冲与三级过载保护链

![](fig/overload_guard.svg){width=64%}

$m$ 路并行扇出将单机长尾概率 $p$ 放大为 $1 - (1 - p)^m$，P95 对冲仅增 5.1% 调用即将聚合 P99 从 178.9 ms 压至 51.6 ms。真实过载时靠限流、舱壁隔离与熔断降级阻断雪崩。

## 旁路缓存租约一致性与三大异常防线

![](fig/cache_defense.svg){width=64%}

64 位单调租约在数据库更新失效时同步作废，拦截迟到脏写并借冷却单飞消除热点击穿。布隆过滤配空值哨兵防穿透，生存期随机抖动配有界哈希顺延分流防雪崩。

## 租约旁路缓存防脏写与防穿透核心实现

::: {.并排 left=55%}
```python
        active = self.leases.get(key)
        if active is None or active[0] != token:
            return "STALE_REJECTED"
        del self.leases[key]
        val = NULL_SENTINEL if value is None else value
        self.store[key] = (val, now + ttl_sec)
        return "STORED"
```

```python
    def invalidate(self, key):
        """数据库更新后删除缓存键并同步作废在途租约，封堵并发旧值回填。"""
        self.store.pop(key, None)
        self.leases.pop(key, None)
```
:::

写后调用 `invalidate` 删除缓存键并同步销毁待决租约，令迟到旧值写回被判为 `STALE_REJECTED`。查库为空时写入 `NULL_SENTINEL` 短效负缓存以拦截重复穿透。

## 异步消息队列削峰填谷与幂等死信治理

![](fig/mq_async.svg){width=64%}

突发写洪峰先以百微秒顺序日志追加缓冲，再由消费者组按分区并发拉取展平为恒速落库流。下游凭唯一业务键幂等去重，超重试上限的坏消息转入死信队列隔离审计。

## 仓库级计算机与多租户虚拟化谱系
<!-- 大纲 云底座虚拟化与容器编排 -->

![](fig/virt_spectrum.svg){width=64%}

仓库级计算机借无阻塞脊叶网解耦算力与存储并将电能使用效率压向 1.10。AWS Nitro 用专用板卡硬件卸载网块虚拟化，Firecracker 微虚拟机以低于 5 MiB 内存兼顾硬隔离与高密度。

## 声明式控制循环、服务网格与在离线混部

![](fig/k8s_mesh.svg){width=64%}

控制器按水平触发循环比对 `etcd` 期望状态与实际状态驱动幂等收敛，并借同组边车透明接管认证与遥测。单机按 `requests` 保底在线，容许零配额 `BestEffort` 借用闲置内存。

## 在线离线超卖准入与内存分级驱逐实现

::: {.并排 left=55%}
```python
        while sum(p["mem_use"] for p in self.pods.values()) > self.mem_cap:
            victim = min(
                self.pods.items(),
                key=lambda kv: (QOS_RANK[kv[1]["qos"]], -(kv[1]["mem_use"] - kv[1]["mem_req"])),
            )[0]
            evicted.append(victim)
            del self.pods[victim]
```

```python
        req_cpu = sum(p["cpu_req"] for p in self.pods.values()) + cpu_req
        req_mem = sum(p["mem_req"] for p in self.pods.values()) + mem_req
        if req_cpu > self.cpu_cap or req_mem > self.mem_cap:
            return False
```
:::

分离承诺配额与实占可将 64 GiB 节点平峰内存利用率从 40.6% 拉升至 78.1%。在线波峰实占越界时，分级驱逐毫秒级回收离线容器组内存以守护在线业务。

## 无服务器冷启动快照与算力状态解耦
<!-- 大纲 无服务器计算与云栈选型 -->

![](fig/serverless_snap.svg){width=64%}

无服务器在空闲期缩容至零，借微虚拟机内存快照按需恢复（重置随机种子）与保活热池大幅压缩启动耗时。短命函数采取搬运数据到算力模式，依托外部托管底座持久化状态。

## 有界负载哈希与无服务器保活池实现

::: {.并排 left=55%}
```python
        if idle_pool:
            free_since = idle_pool.pop()
            instance_sec += (t - free_since) + exec_sec
            latencies_ms.append(warm_ms + exec_sec * 1000.0)
            idle_pool.append(t + exec_sec)
        else:
            cold_starts += 1
            init_sec = cold_ms / 1000.0
```

```python
            for step in range(len(self.ring)):
                _, cand = self.ring[(idx + step) % len(self.ring)]
                if (not bounded) or loads[cand] < cap:
                    chosen = cand
                    break
            loads[chosen] += 1
```
:::

有界负载一致性哈希在主分片触顶时顺时针溢出，将最热节点负载从 278 次封顶至 125 次。60 秒保活配 28 ms 快照恢复仅耗常驻机 6.6% 实例秒即可将 P99 压至 78.0 ms。

## 云端执行抽象与分布式架构选型对照

| 云端层次与执行范式 | 隔离边界与启动 | 状态与弹性计费粒度 | 代表系统与负载 |
|---|---|---|---|
| 双级网关与缓存队列 | 限流配租约与日志 | 会话外置，读缓存写削峰 | Maglev、Memcached、Kafka |
| 硬件卸载虚拟机 | 独立内核配板卡，秒级 | 云块盘长驻，按秒计费 | AWS Nitro EC2，自建库 |
| 声明式编排容器组 | 共享内核或微虚机 | 扁平网络，混部高利用 | Borg、Kubernetes，微服务 |
| 事件驱动无服务器 | 微虚机快照，十毫秒级 | 算力状态解耦，缩至零 | AWS Lambda，突发事件流 |

中心化云机房围绕算力状态解耦与多租户统计复用完成了全栈演进。下一节将跳出单一管理域，探讨广域去中心化的对等网络与分布式操作系统。
