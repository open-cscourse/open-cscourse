# Web 与应用层

## 分层域名系统三级授权与生存时间缓存
<!-- 大纲 分层域名寻址与多路并发演进 -->

![](fig/dns_hierarchy_cache.svg){width=64%}

客户端递归查询与本地解析器迭代查询协同遍历根、顶级域与权威三级树。CNAME 解耦业务名与节点地址，多级 TTL 缓存将常规寻址压入毫秒级。

## 域名授权缓存截断与 CNAME 追踪实现

::: {.并排 left=55%}
```python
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

长保鲜期 NS 委派缓存使冷启动的 6 次外网查询在末端刷新时降至 1 次。重大机房割接前需预先调低 TTL，收敛新旧地址并存窗口。

## HTTP 演进与跨层队头阻塞消解机制

![](fig/http_evolution_hol.svg){width=64%}

HTTP/2 借二进制分帧交错复用多条流，消除了 HTTP/1.1 应用层串行阻塞。HTTP/3 在 UDP 上运行用户态 QUIC，按流独立重传以根除 TCP 跨流冻结。

## HTTP/2 传输层阻塞对比 HTTP/3 流隔离

::: {.并排 left=55%}
```python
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

大流首包丢失时，HTTP/2 无辜短流被内核 TCP 连带扣留推迟 38.0 ms。相同条件下 HTTP/3 完好短流按时向上交付，跨流延迟惩罚为 0.0 ms。

## TLS 1.3 单往返握手与 QUIC 防中间盒僵化
<!-- 大纲 加密握手融合与服务端实时交付 -->

![](fig/tls13_handshake_quic.svg){width=64%}

TLS 1.3 首包携带 ECDHE 公钥并经证书链验签导出密钥，达成 1-RTT 握手。QUIC 借 UDP 外壳穿透防火墙并全面加密控制头，阻断中间盒协议僵化。

## REST 文本接口与 gRPC 二进制远程调用

![](fig/rest_vs_grpc.svg){width=64%}

REST 采用自描述 JSON 文本编码，免预编译且契合浏览器与开放公网接口。gRPC 基于 HTTP/2 与 Protobuf 二进制强模式编码，支撑微服务高速调用。

## 静态文件服务 sendfile 内核零拷贝通路

![](fig/server_zerocopy.svg){width=64%}

传统 `read` 加 `write` 触发 4 次特权级切换与 2 次冗余处理器内存拷贝。`sendfile` 配合网卡分散聚集 DMA 直读内核页缓存，实现 0 次处理器拷贝。

## WebSocket 全双工帧与大模型 SSE 流式推送

![](fig/websocket_vs_sse.svg){width=64%}

WebSocket 经 101 握手升级为双向轻量帧通道，适用于协同编辑与实时对战。服务端发送事件 SSE 基于原生 HTTP 长响应，成为大模型逐词元输出标准。

## 服务端发送事件编码与跨字节块增量解析

::: {.并排 left=55%}
```python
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

客户端须在字节缓冲中找齐 `b"\n\n"` 后再解码，防止跨块劈开多字节 UTF-8。结合异步 ASGI 协程池与网关免缓冲转发，单机可维持数万条实时词元流。

## 全球边缘 CDN 条件缓存与回源收敛架构
<!-- 大纲 边缘内容分发缓存与工程选型 -->

![](fig/cdn_edge_cache.svg){width=64%}

任播与智能 DNS 引导终端就近接入边缘节点，保鲜期内命中实现零回源流量。期满后借 `ETag` 与 304 零载荷续期，配合回源收敛保护源站带宽与连接池。

## 应用层核心协议机制与工程选型对照

| 技术维度 | 核心协议机制 | 工程选型准则 |
|---|---|---|
| 名字寻址 | 三级授权树、CNAME、TTL | 长 TTL 降延迟，割接前调低 TTL 收窗口 |
| 多路传输 | 幂等语义、HTTP/2、QUIC | 仅重试幂等请求，弱网启用 QUIC 隔丢包 |
| 远程调用 | TLS 1.3、REST、gRPC | 开放接入选 JSON，内部微服务选 Protobuf |
| 服务交付 | `sendfile`、ASGI、SSE | 静态走零拷贝，大模型词元流选原生 SSE |
| 边缘分发 | 反向代理、`ETag` 304 | 哈希文件名配长缓存，入口页配协商校验 |

广域网应用层寻址、加密多路传输与边缘缓存体系至此贯通。下一节将深入数据中心内部，剖析内核旁路网络栈与 RDMA 高速互连。
