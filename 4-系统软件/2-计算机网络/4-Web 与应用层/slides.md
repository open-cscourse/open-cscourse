# Web 与应用层

## 本节逻辑脉络与核心问题

<!-- 大纲 DNS 分层寻址与多级缓存 -->

![](fig/roadmap.svg){width=74%}

应用层在底层传输通道之上解决全球名字寻址、多路并发报文交互、服务端极速数据交付与边缘缓存分发四大核心系统问题。

## DNS 三级树状授权、别名间接层与 TTL 缓存

![](fig/dns_hierarchy_cache.svg){width=66%}

客户端递归查询与本地解析器迭代查询协同遍历根、顶级域与权威三级树；`CNAME` 解耦业务名与节点 IP，多级 `TTL` 缓存将寻址压入毫秒级。

## 分层 DNS 授权缓存截断与 CNAME 追踪实现

::: {.并排 left=52%}
```python
            auth_ns = self._get_cached((domain, "NS"), now_s)
            if auth_ns is None:
                tld_ns = self._get_cached((tld, "NS"), now_s)
                if tld_ns is None:
                    queries += 1
                    tld_ns, ttl = self.root_zone[(tld, "NS")]
                    self.cache[(tld, "NS")] = (tld_ns, now_s + ttl)
                queries += 1
                auth_ns, ttl = self.zones[tld_ns][(domain, "NS")]
                self.cache[(domain, "NS")] = (auth_ns, now_s + ttl)
```

```python
            queries += 1
            zone = self.zones[auth_ns]
            if (target, "A") in zone:
                ip, ttl = zone[(target, "A")]
                self.cache[(target, "A")] = (ip, now_s + ttl)
                return ip, queries
            if (target, "CNAME") in zone:
                alias, ttl = zone[(target, "CNAME")]
                self.cache[(target, "CNAME")] = (alias, now_s + ttl)
                target = alias
                continue
```
:::

长保鲜期 `NS` 授权缓存使常规查询直接跳过根与顶级域，同时在修改记录时引入剩余 `TTL` 传播窗口。

## HTTP 四代协议演进与跨层队头阻塞消解

<!-- 大纲 HTTP 演进与队头阻塞消解 -->

![](fig/http_evolution_hol.svg){width=66%}

`HTTP/2` 二进制分帧消除了 `HTTP/1.1` 应用层串行阻塞，却受制于单 TCP 丢包跨流冻结；`HTTP/3` 基于 UDP 用户态 QUIC 彻底隔离每条流。

## HTTP/2 传输层阻塞对比 HTTP/3 QUIC 流隔离

::: {.并排 left=50%}
```python
    h2_done = {}
    h2_base = 2.5 * rtt_ms
    tcp_hol_freeze_until = 0.0
    for idx, (sid, is_last) in enumerate(frames):
        wire_arrival = h2_base + (idx + 1) * tx_ms + 0.5 * rtt_ms
        if idx in lost_set:
            tcp_hol_freeze_until = max(tcp_hol_freeze_until, wire_arrival + rtt_ms)
        app_deliver = max(wire_arrival, tcp_hol_freeze_until)
        if is_last:
            h2_done[sid] = round(app_deliver, 2)
```

```python
    h3_done = {}
    h3_base = 1.5 * rtt_ms
    stream_freeze = {sid: 0.0 for sid in range(len(stream_chunks))}
    for idx, (sid, is_last) in enumerate(frames):
        wire_arrival = h3_base + (idx + 1) * tx_ms + 0.5 * rtt_ms
        if idx in lost_set:
            stream_freeze[sid] = max(stream_freeze[sid], wire_arrival + rtt_ms)
        app_deliver = max(wire_arrival, stream_freeze[sid])
        if is_last:
            h3_done[sid] = round(app_deliver, 2)
```
:::

首包属大流丢失时，`HTTP/2` 无辜短流被连带冻结推迟 `+38.0 ms`，而 `HTTP/3` 短流延迟惩罚为 `+0.0 ms`。

## Web 服务器 sendfile 零拷贝与实时流式架构

<!-- 大纲 Web 零拷贝与流式推送架构 -->

![](fig/server_zerocopy_sse.svg){width=66%}

静态服务借内核页缓存配合 `sendfile` 与网卡分散聚集 DMA 免除用户态往返拷贝；动态服务依托常驻进程协程池与 SSE 支撑实时流式推送。

## 服务端发送事件 SSE 编码与跨块流式解析

::: {.并排 left=46%}
```python
def format_sse_event(data_str, event="token", event_id=None):
    """将服务端增量事件编码为标准 text/event-stream 双换行分块字节串。"""
    lines = []
    if event_id is not None:
        lines.append(f"id: {event_id}")
    if event:
        lines.append(f"event: {event}")
    for line in data_str.split("\n"):
        lines.append(f"data: {line}")
    return ("\n".join(lines) + "\n\n").encode("utf-8")
```

```python
    for chunk in byte_chunks:
        raw_buf.extend(chunk)
        while True:
            sep_idx = raw_buf.find(b"\n\n")
            if sep_idx == -1:
                break
            block = bytes(raw_buf[:sep_idx]).decode("utf-8")
            del raw_buf[: sep_idx + 2]
```
:::

基于原生 HTTP 的 `text/event-stream` 双换行分块推送已成为大语言模型在线服务逐词元流式输出的工业标准。

## 反向代理、边缘 CDN 条件缓存与协议僵化

<!-- 大纲 边缘 CDN 与中间盒协议僵化 -->

![](fig/cdn_proxy_ossification.svg){width=66%}

反向代理统管入口卸载与路由，边缘 CDN 结合 `max-age` 与 `ETag` `304` 校验削减回源带宽；QUIC 借 UDP 外壳与全加密突破中间盒僵化。

## Web 与应用层核心机制及工程权衡对照

| 核心维度 | 关键协议与系统机制 | 架构权衡与工程实践法则 |
|---|---|---|
| 分层域名寻址 | 三级树授权、递归加迭代、`CNAME` | 长 `TTL` 压低寻址延迟，机房割接前调低 `TTL` 缩窗口 |
| HTTP 协议演进 | 幂等语义、二进制分帧、QUIC 独立流 | 仅自动重试幂等请求，移动弱网优先 `HTTP/3` 隔离丢包 |
| 静态与动态服务 | 页缓存 `sendfile`、WSGI/ASGI 池 | 静态文件走内核零拷贝，高并发长连接动态网关选异步 ASGI |
| 实时流式通信 | WebSocket 升级、`SSE` 文本事件流 | 协同对战选全双工 WebSocket，大模型逐词元输出选 `SSE` |
| 边缘缓存中间盒 | 反向代理、`ETag/304`、UDP 全加密 | 内容哈希文件名配长保鲜，加密传输控制头防中间盒篡改 |

公网应用层协议演进至此贯通，第 4.2.5 节将深入数据中心内部剖析内核旁路网络栈与 RDMA 高速互连。
