# 传输层与套接字编程

## 本节逻辑脉络与核心问题

<!-- 大纲 多路复用与可靠传输原理 -->

![](fig/roadmap.svg){width=74%}

传输层借助端口五元组把主机级尽力转发扩展为进程间通道。本节依次剖析可靠滑动窗口、连接状态机、双窗口速率控制与流式分帧编程。

## 流水线滑动窗口、SACK 选择重传与超时消歧

![](fig/reliable_sliding_window.svg){width=67%}

按字节编址滑动窗口配合接收端乱序缓存与 SACK 仅精准补发缺失段；自适应超时结合四倍偏差裕度与 Karn 消歧规则根除伪重传风暴。

## RFC 6298 自适应 RTO 估算与 Karn 规则实现

```python
    def observe_rtt(self, sample_s, is_retrans=False):
        """采信未重传报文段的纯净往返时间样本并更新 SRTT、RTTVAR 与 RTO。"""
        if is_retrans:
            return self.rto
        if self.srtt is None:
            self.srtt = sample_s
            self.rttvar = sample_s / 2.0
        else:
            alpha, beta = 0.125, 0.25
            self.rttvar = (1.0 - beta) * self.rttvar + beta * abs(self.srtt - sample_s)
            self.srtt = (1.0 - alpha) * self.srtt + alpha * sample_s
        raw_rto = self.srtt + max(self.g, 4.0 * self.rttvar)
        self.rto = min(self.max_rto, max(self.min_rto, raw_rto))
        return self.rto
```

指数加权移动平均兼顾均值追踪与抖动放宽；重传报文段因存在首次发送与重传发送的时间歧义被严格拒用，连续超时直接触发阈值翻倍。

## TCP 三次握手双队列与四次挥手 2MSL 状态机

<!-- 大纲 TCP 连接状态机与 2MSL 等待 -->

![](fig/tcp_handshake_fsm.svg){width=67%}

随机初始序列号抵御旧游荡包污染与盲注，无状态 SYN Cookie 化解半连接洪泛；主动关闭方驻留 2MSL 兜底末次确认并令网内残余包自然消亡。

## 接收端流量控制与网络拥塞控制双窗口闭环

<!-- 大纲 流量控制与拥塞控制演进 -->

![](fig/flow_congestion_control.svg){width=67%}

接收窗口 `rwnd` 保护慢接收端内核缓冲，拥塞窗口 `cwnd` 保护多流共享路由器队列；深缓冲下丢包锯齿诱发高延迟，BBR 直接锚定带宽延迟积。

## 丢包反馈缓冲膨胀对比 BBR 带宽延迟积锚定

::: {.并排 left=49%}
```python
    for _ in range(rounds):
        inflight = min(int(cwnd), rwnd_pkts)
        if inflight > btl_bw_pkts + q_cap_pkts:
            delivered = btl_bw_pkts
            q_occ = q_cap_pkts
            ssthresh = max(2.0, cwnd / 2.0)
            cwnd = ssthresh
        else:
            delivered = min(inflight, btl_bw_pkts)
            q_occ = max(0, inflight - btl_bw_pkts)
            cwnd = cwnd * 2.0 if cwnd < ssthresh else cwnd + 1.0
        reno_deliv.append(delivered)
        reno_rtts.append(rt_prop_ms + q_occ * ms_per_q_pkt)
```

```python
    for r in range(rounds):
        if r < 4:
            target = min(rwnd_pkts, int(2 ** (r + 1)))
        else:
            bdp = est_bw * (est_rt / rt_prop_ms)
            target = min(rwnd_pkts, max(1, round(gains[r % 8] * bdp)))
        inflight = min(target, btl_bw_pkts + q_cap_pkts)
        delivered = min(inflight, btl_bw_pkts)
        q_occ = max(0, inflight - btl_bw_pkts)
        rtt_now = rt_prop_ms + q_occ * ms_per_q_pkt
        est_bw = max(est_bw, float(delivered))
        est_rt = min(est_rt, rtt_now)
```
:::

在 `40 ms` 传播往返、`30` 包深缓冲链路上，Reno 稳态往返膨胀至 `121.40 ms`，BBR 则维持在 `40.80 ms`。

## POSIX 套接字生命周期与无边界字节流分帧

<!-- 大纲 套接字契约与长度前缀分帧 -->

![](fig/socket_stream_framing.svg){width=67%}

监听句柄与已连接句柄各司其职，`shutdown` 支持全双工优雅半关闭；TCP 属于无消息边界字节流，须靠定长长度前缀分帧与循环读取还原报文。

## 长度前缀分帧读写与规避 Nagle 尾延迟实现

::: {.并排 left=51%}
```python
def recv_exact(sock, num_bytes):
    """在无消息边界的 TCP 字节流上循环读取，直至凑齐精确的 num_bytes 字节或遇对端关闭。"""
    buf = bytearray()
    while len(buf) < num_bytes:
        chunk = sock.recv(num_bytes - len(buf))
        if not chunk:
            raise EOFError(f"peer closed early after {len(buf)}/{num_bytes} bytes")
        buf.extend(chunk)
    return bytes(buf)
```

```python
def send_frame(sock, payload_bytes):
    """将 4 字节大端长度前缀与有效载荷在用户态合并为单次写入，规避 Nagle 拆写互锁。"""
    header = struct.pack("!I", len(payload_bytes))
    sock.sendall(header + payload_bytes)


def recv_frame(sock):
    """先精确读取 4 字节大端长度头，再按解析出的长度精确读取完整应用层帧载荷。"""
    (length,) = struct.unpack("!I", recv_exact(sock, 4))
    return recv_exact(sock, length)
```
:::

用户态单次合包写入配合 `TCP_NODELAY` 彻底根除 Nagle 攒小包同延迟确认叠加造成的 `40 ms` 互等尾延迟。

## 传输层核心机制与工程调优要点对照

| 核心维度 | 关键状态与协议机制 | 常见故障隐患与工程应对法则 |
|---|---|---|
| 多路复用与可靠传输 | 五元组定位、按字节序号、SACK、`SRTT` | 禁采重传样本防污染，超时指数退避防雪崩 |
| 连接建立与安全释放 | 随机 ISN、双监听队列、四次挥手半关闭 | `SYN Cookie` 防洪泛，客户端主动关减服务端 `TIME_WAIT` |
| 接收端流量控制 | 首部通告 `rwnd`、窗口缩放、持续定时器 | `1 B` 零窗口探测破除窗口更新 `ACK` 丢失死锁 |
| 网络拥塞控制演进 | 慢启动、AIMD 快速恢复、ECN、BBR 步调 | 深缓冲下启用 ECN 或 BBR 将在途量锚定在 `1 BDP` |
| 套接字流式交互 | `accept` 独立句柄、长度前缀分帧、`shutdown` | 循环 `recv_exact` 破拆包合并，设 `TCP_NODELAY` 降尾延迟 |

单线程阻塞读写难以支撑十万级并发空闲长连接，第 4.2.3 节将引入事件驱动输入输出多路复用与异步模型。
