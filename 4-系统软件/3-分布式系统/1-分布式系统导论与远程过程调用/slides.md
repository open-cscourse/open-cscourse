# 分布式系统导论与远程过程调用

## 本节逻辑脉络与核心问题

<!-- 大纲 分布式系统导论 -->

![](fig/roadmap.svg){width=73%}

横向扩展与高可用驱动系统跨越单机边界。本节依次剖析部分失效与超时歧义、存根与二进制演进编码、幂等去重语义以及多路复用韧性治理。

## 网络超时二义性与分布式故障模型谱系

![](fig/partial_failure_ambiguity.svg){width=67%}

客户端超时无响应时无法仅凭传输层区分去程丢包、已执行但回包丢失与远端停顿三种真相；工程存储普遍立足部分同步网络与崩溃恢复模型。

## IDL 存根生成与紧凑 TLV 二进制序列化

<!-- 大纲 远程过程调用 -->

![](fig/rpc_idl_marshalling.svg){width=66%}

接口定义语言自动生成客户端存根与服务端骨架，化解指针隔离与字节序异构；TLV 省去字段名字符串，依托唯一字段编号支撑滚动升级。

## Varint 变长编码与模式演进未知字段保留

::: {.并排 left=48%}
```python
def zigzag_encode(n):
    """将 64 位有符号整数折叠映射为小无符号整数，避免小负数占用 10 字节补码。"""
    return ((n << 1) ^ (n >> 63)) & MASK64


def encode_varint(val):
    """按每字节低 7 位载荷、最高位续传标志（MSB）编码无符号变长整数。"""
    if val < 0:
        raise ValueError("encode_varint requires non-negative integer; apply zigzag first")
    out = bytearray()
    while val >= 0x80:
        out.append((val & 0x7F) | 0x80)
        val >>= 7
    out.append(val)
    return bytes(out)
```

```python
        if fno in schema:
            name, ftype = schema[fno]
            if ftype == "uint" and wtype == WIRE_VARINT:
                decoded[name] = raw_val
            elif ftype == "sint" and wtype == WIRE_VARINT:
                decoded[name] = zigzag_decode(raw_val)
            elif ftype == "str" and wtype == WIRE_LEN:
                decoded[name] = raw_val.decode("utf-8")
            else:
                raise TypeError(f"wire_type mismatch on field {fno}")
        else:
            unknown.extend(buf[field_start:pos])
    return decoded, bytes(unknown)
```
:::

测试中四字段消息由紧凑 JSON 的 `62 B` 缩至 `18 B`，旧版网关无损保留 `8 B` 未知字段透传下游。

## 远程调用故障语义与持久化滑动窗口去重

<!-- 大纲 远程调用的语义与实现 -->

![](fig/rpc_semantics_dedup.svg){width=67%}

无去重时至少一次重试仅适用于天然幂等操作；非幂等业务须靠唯一请求号配合同事务持久化去重表与捎带确认裁剪达成单次生效语义。

## 滑动窗口水位裁剪与原子持久化去重实现

::: {.并排 left=46%}
```python
    def _trim_client_window(self, client_id, ack_seq):
        """根据客户端捎带确认的 ack_seq 裁剪已收妥的历史去重项，防止去重表无限膨胀。"""
        prev = self.trimmed_seq.get(client_id, 0)
        if ack_seq > prev:
            for s in range(prev + 1, ack_seq + 1):
                self.dedup_cache.pop((client_id, s), None)
            self.trimmed_seq[client_id] = ack_seq
```

```python
        if self.enable_dedup:
            self._trim_client_window(client_id, ack_seq)
            if seq <= self.trimmed_seq.get(client_id, 0):
                raise RuntimeError(f"stale duplicate seq={seq} already trimmed")
            if (client_id, seq) in self.dedup_cache:
                return self.dedup_cache[(client_id, seq)]
```
:::

业务修改与去重缓存同写预写日志落盘，即使服务端断电重启也能精准重放历史结果并拦截低于水位线的远古重复包。

## 单连接乱序多路复用与全链路防雪崩治理

![](fig/rpc_multiplex_resilience.svg){width=67%}

单连接注入 `request_id` 支持乱序响应匹配消除队头阻塞，P2C 二选一规避慢节点积压，截止时间传递与全抖动退避切断重试风暴。

## 二选一负载均衡与全链路截止时间预算扣减

::: {.并排 left=47%}
```python
def pick_p2c_backend(backends, rng=random):
    """二选一最少未决请求负载均衡（Power of Two Choices），规避慢节点队列堆积。"""
    healthy = [b for b in backends if b["healthy"]]
    if not healthy:
        raise RuntimeError("no healthy backend available")
    if len(healthy) == 1:
        return healthy[0]
    c1, c2 = rng.sample(healthy, 2)
    return c1 if c1["inflight"] <= c2["inflight"] else c2
```

```python
def propagate_deadline_chain(initial_budget_ms, hop_exec_ms, net_hop_ms=2.0):
    """全链路截止时间传递仿真，每跳扣减耗时与网络开销，预算耗尽时立即拦截下游僵尸调用。"""
    remaining = float(initial_budget_ms)
    executed_hops = []
    for hop_name, cost_ms in hop_exec_ms:
        if remaining <= 0.0:
            return {"status": "DEADLINE_EXCEEDED", "executed": executed_hops, "remaining_ms": 0.0}
        executed_hops.append(hop_name)
        remaining -= (cost_ms + net_hop_ms)
    if remaining < 0.0:
        return {"status": "DEADLINE_EXCEEDED", "executed": executed_hops, "remaining_ms": 0.0}
    return {"status": "OK", "executed": executed_hops, "remaining_ms": round(remaining, 2)}
```
:::

P2C 对积压慢节点实现零误派；上游预算耗尽时下游入口当即短路返回，免除无效僵尸查询消耗连接池。

## 远程过程调用核心机制与工程防线对照

| 核心维度 | 关键状态与协议机制 | 常见故障隐患与工程应对法则 |
|---|---|---|
| 部分失效与模型 | 无共享内存、时钟漂移、崩溃恢复 | 认清超时三种不可区分真相，靠 WAL 恢复状态 |
| 跨语言序列化 | IDL 存根骨架、TLV、Varint 与 ZigZag | 保留未知字段向前兼容，废弃字段标 `reserved` 禁复用 |
| 故障调用语义 | 天然幂等、`(client_id, seq)` 去重表 | 业务变更与去重同事务落盘，借 `ack_seq` 裁剪旧项 |
| 多路复用与选路 | 单连接 `request_id` 帧、服务发现、P2C | 乱序回包查表唤醒协程，随机二选一绕开慢节点 |
| 全链路韧性治理 | 剩余截止时间透传、全抖动退避、熔断器 | 预算归零即刻快速失败，全抖动配重试预算防雪崩 |

单次跨机通信就绪后，面对无全局精确物理时钟的多节点并发事件因果定序与一致性语义，第 4.3.2 节将深入展开。
