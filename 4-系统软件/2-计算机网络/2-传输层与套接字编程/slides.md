# 传输层与套接字编程

## 端口五元组分用与监听双队列流转

<!-- 大纲 多路分用与滑动窗口可靠传输 -->

![](fig/demux_listen_queues.svg){width=64%}

无连接 UDP 按目的地址与目的端口二元组分用数据报并保留消息边界，面向连接 TCP 借完整五元组哈希隔离同监听端口下的海量并发会话。服务端监听句柄 `lfd` 通过半连接池（满载切换无状态 SYN Cookie）与全连接队列解耦握手，经 `accept` 摘出专属句柄 `cfd` 执行读写。

## 按字节滑动窗口与 SACK 快速重传

![](fig/sliding_window_sack.svg){width=64%}

流水线滑动窗口允许未获确认前连续拍发最多 $W$ 字节在途数据，克服停止等待在长往返链路上的极低信道利用率。接收端利用乱序缓存暂存越序抵达分段并回传 SACK 区间账单，引导发送端在集齐三次重复确认后仅快速重传缺失字节段。

## 自适应往返估算与 Karn 重传时间消歧

![](fig/rto_karn_estimator.svg){width=64%}

RFC 6298 对纯净往返样本采用指数加权移动平均同步追踪均值 SRTT 与波动偏差 RTTVAR，以四倍偏差撑开动态超时裕度。针对重传段确认无法分辨归属首传或重传的时间歧义，Karn 规则严格拒采重传样本并在连续超时时将阈值翻倍退避。

## RFC 6298 超时估算器代码与定量轨迹

::: {.并排 left=55%}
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

| 观测事件序列 | SRTT | RTTVAR | RTO 阈值 |
|---|---|---|---|
| 首笔纯净样本 100 ms | 100.0 ms | 50.0 ms | 300.0 ms |
| 次笔纯净样本 120 ms | 102.5 ms | 42.5 ms | 272.5 ms |
| 重传回执 15 ms | 保持不变 | 保持不变 | 272.5 ms |
| 连续超时退避 | 保持不变 | 保持不变 | 545.0 ms |

标记 `is_retrans=True` 的虚假短间隔被直接拦截，避免污染历史均值诱发伪重传风暴。
:::

## 三次握手防历史重连与四次挥手 2MSL

<!-- 大纲 连接状态机与双窗口速率控制 -->

![](fig/handshake_teardown_fsm.svg){width=64%}

三次握手同步双方随机初始序列号，并借客户端序号核验发送 RST 撤除网内滞留的历史迟到建连请求。四次挥手支持全双工独立半关闭反向续传，主动关闭方强制驻留 TIME_WAIT 满 2MSL 以兜底末次确认丢失并消亡网内游荡旧包。

## 接收通告流控对比 AIMD 锯齿与 BBR

![](fig/flow_aimd_bbr.svg){width=64%}

发送在途上限受接收端首部通告窗口 rwnd（配 1 B 零窗口探测防死锁）与本地拥塞窗口 cwnd 较小值共同约束。丢包反馈型 AIMD 在深缓冲路由器上必须灌满整座队列才折半诱发高排队延迟，BBR 则独立探测带宽与最小往返将步调锚定在 1 BDP。

## BBR 带宽延迟积探测实现与深队列对比

::: {.并排 left=55%}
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

| 链路与窗口配置 | 算法 | 稳态吞吐 | 稳态往返 |
|---|---|---|---|
| 40 ms 往返 + 30 包深队列 | Reno | 10.0 包/轮 | 121.40 ms |
| 40 ms 往返 + 30 包深队列 | BBR | 9.80 包/轮 | 40.80 ms |
| 收紧接收窗 `rwnd_pkts=4` | 二者 | 4.0 包/轮 | 40.00 ms |

八拍增益循环周期性上探带宽并排空微队列，在拿满瓶颈吞吐的同时消除了深队列缓冲膨胀。
:::

## 套接字内核缓冲边界与长度前缀分帧

<!-- 大纲 套接字分帧与 QUIC 多流复用 -->

![](fig/socket_buffer_framing.svg){width=64%}

`send` 成功返回仅代表字节已拷入本机内核发送缓冲 `SO_SNDBUF`，`shutdown(SHUT_WR)` 可无视引用计数直接发 FIN 执行半关闭。TCP 属于无消息边界连续字节流，应用层须借 4 B 大端长度前缀与循环精确读取还原离散报文。

## 循环精确读取与防 Nagle 尾延迟合包实现

::: {.并排 left=55%}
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


def send_frame(sock, payload_bytes):
    """将 4 字节大端长度前缀与有效载荷在用户态合并为单次写入，规避 Nagle 拆写互锁。"""
    header = struct.pack("!I", len(payload_bytes))
    sock.sendall(header + payload_bytes)
```

用户态将 4 B 帧头与帧体合并为单次写入并开启 `TCP_NODELAY`，可彻底避开分次小写入触发的 Nagle 攒包与对端延迟确认 40 ms 双向互等尾延迟。

接收端循环调用 `recv` 精确凑满目标字节数，遇对端半途异常断连返回空串 `b""` 时立即抛出 `EOFError` 拦截残缺半包。
:::

## 单流队头阻塞对比用户态 QUIC 多流复用

![](fig/tcp_hol_vs_quic.svg){width=64%}

单条内核 TCP 字节流不感知上层逻辑流边界，任一分段丢失都会卡住 `rcv_nxt` 阻塞后续所有已达并发流。QUIC 在 UDP 之上于用户态为每条流维护独立偏移缓冲与递增包号，融合 TLS 1.3 实现 1-RTT/0-RTT 加密建连与无阻塞多流交付。

## 传输层核心机制与生产工程契约总结

| 核心机制维度 | 协议与内核状态契约 | 线上典型隐患与工程应对 |
|---|---|---|
| 多路分用与双队列 | UDP 二元组，TCP 五元组，`lfd` 与 `cfd` 分离 | 半连接洪泛启用 SYN Cookie，防临时源端口耗尽 |
| 滑动窗口与超时 | 按字节序号，SACK 选择重传，SRTT 四倍偏差 | Karn 规则拒采重传样本，连续超时指数退避 |
| 连接状态机演化 | 随机 ISN，三次握手防旧连，四次挥手 2MSL | 排查 `close` 遗漏致 CLOSE_WAIT 泄漏，复用连接池 |
| 双窗口速率控制 | `min(cwnd, rwnd)`，1 B 零窗口探测，AIMD 与 BBR | 深队列链路启用 ECN 或 BBR 锚定 1 BDP 降延迟 |
| 套接字分帧与多流 | 内核收发缓冲边界，4 B 长度前缀，用户态 QUIC | 用户态合包加 `TCP_NODELAY`，弱网多流用 QUIC 破队头阻塞 |

单线程阻塞套接字无法同时守候海量静默长连接，下一小节将引入输入输出多路复用与异步事件驱动模型。
