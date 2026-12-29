# 分布式系统导论与远程过程调用

## 部分故障与网络超时三态模糊性

<!-- 大纲 部分故障与分布式边界 -->

![](fig/partial_failure_ambiguity.svg){width=64%}

单机进程共享地址空间与供电边界，本地调用仅存在正常返回与整机同毁两种结局。跨网调用超时后，调用方单凭传输层无法区分去程丢包、已落盘但回包丢失与远端慢停顿三种真相。

## 分布式计算八大谬误与位置透明代价

![](fig/eight_fallacies_cost.svg){width=64%}

位置透明假象将跨网通信伪装为纳秒级内存读取，掩盖了高出四至六个量级的网络延迟与带宽约束。现代远程过程调用框架强制在接口契约中显式传入截止时限并暴露网络错误码。

## 接口定义语言与远程过程调用存根链路

<!-- 大纲 存根链路与二进制模式演进 -->

![](fig/rpc_stub_skeleton_flow.svg){width=64%}

接口定义语言契约自动编译生成客户端存根与服务端骨架，化解虚拟指针失效、字节序差异与对齐异构。存根负责参数扁平化编组与长度前缀分帧，骨架拆帧路由并反序列化还原入参对象。

## 标签长度值变长编码与零拷贝扁平布局

![](fig/tlv_evolution_zerocopy.svg){width=64%}

模式驱动二进制格式省去字段名字符串，凭唯一字段编号与线型标签容许旧节点无损透传未知字段，废弃编号须标 `reserved` 禁复用。零拷贝扁平布局借偏移表原地直读，免除反序列化堆分配。

## 变长整数压缩与未知字段无损透传实现

::: {.并排 left=55%}
```python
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

变长整数每字节低 7 位存有效载荷、最高位作续传标志，配合有符号折叠映射将四字段报文从紧凑 JSON 的 62 B 压缩至 18 B。

旧版网关解码时按线型跨度将新增字段的 8 B 原字节保留在 `unknown` 切片中透传下游，支撑集群零停机滚动升级。
:::

## 远程调用三级故障语义与幂等去重演进

<!-- 大纲 幂等去重与全链路韧性运行时 -->

![](fig/rpc_invocation_semantics.svg){width=64%}

不重试虽无重复副作用却惧怕瞬时丢包，盲目重传的至少一次语义仅对只读查询或主键覆盖写等天然幂等操作安全。非幂等扣款须携带唯一幂等键配合同事务持久化去重表，达成可观测单次生效。

## 滑动窗口水位裁剪与同事务持久化去重

::: {.并排 left=55%}
```python
    def _trim_client_window(self, client_id, ack_seq):
        """根据客户端捎带确认的 ack_seq 裁剪已收妥的历史去重项，防止去重表无限膨胀。"""
        prev = self.trimmed_seq.get(client_id, 0)
        if ack_seq > prev:
            for s in range(prev + 1, ack_seq + 1):
                self.dedup_cache.pop((client_id, s), None)
            self.trimmed_seq[client_id] = ack_seq
```

业务余额修改与 `(client_id, seq)` 去重结果同写一条预写式日志原子落盘，即使服务端断电重启也能重放历史结果 400 免于二次扣款。

客户端捎带累积确认 `ack_seq` 持续推进裁剪水位线 `trimmed_seq`，回收旧缓存并当场拦截滞留的远古重复包。
:::

## 单连接乱序多路复用与二选一客户端选路

![](fig/rpc_multiplex_discovery.svg){width=64%}

单条常驻长连接在帧头注入 4 B `request_id`，令 5 ms 快查询越过 80 ms 慢查询乱序返回并唤醒对应协程，消除应用层队头阻塞。客户端订阅租约注册中心，借随机二选一挑选未决更少节点绕开慢实例。

## 尾部截止期传播、全抖动退避与三态熔断

![](fig/deadline_jitter_breaker.svg){width=64%}

多跳调用链逐跳扣减耗时并透传剩余预算，归零即在入口抛出 `DEADLINE_EXCEEDED` 短路截断无效僵尸请求。指数退避全抖动采样配合 10% 重试预算与三态熔断器，切断同步惊群与级联雪崩。

## 二选一客户端选路与指数退避全抖动实现

::: {.并排 left=55%}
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

随机抽取两台健康候选实例并比较本地在途未决计数 `inflight`，在 60 次派发中对积压 18 笔请求的慢节点实现零误派，且避免全局最闲单选的群体振荡。

配合 `[0, min(cap, base * 2^k)]` 均匀随机退避采样，将同步重试脉冲平滑铺展到时间窗内。
:::

## 远程过程调用核心机制与容错防线对照

| 系统维度 | 核心协议机制 | 生产级容错准则 |
| --- | --- | --- |
| 部分故障边界 | 部分同步网络、崩溃恢复模型 | 认清超时三态模糊性，显式暴露时限与错误码 |
| 跨语言序列化 | IDL 存根骨架、TLV、零拷贝表 | 无损保留未知字段，废弃号标 `reserved` 禁复用 |
| 故障调用语义 | 天然幂等、`(client_id, seq)` | 状态与去重同写 WAL，借 `ack_seq` 水位裁剪内存 |
| 复用与负载均衡 | 单连接 `request_id`、租约与 P2C | 乱序回包唤醒协程，随机二选一规避慢节点积压 |
| 全链路过载韧性 | 剩余截止期透传、全抖动、熔断器 | 预算归零入口即拦截，随机抖动配重试预算防雪崩 |

跨机点对点调用防线齐备后，下一小节将聚焦无全局精确物理时钟下的跨机因果逻辑时钟与多副本一致性模型。
