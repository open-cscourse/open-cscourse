# 网络体系结构与网络层

## 五层协议封装与网际协议沙漏细腰
<!-- 大纲 分组统计复用与局域网交换 -->

![](fig/hourglass_encap.svg){width=64%}

发送端自顶向下逐层封装首部，交换机与路由器分别仅解封至帧头与网际首部。网际协议细腰向下屏蔽异构介质，向上将重传保序交由终端传输层承担。

## 分组交换单跳四维延迟与排队发散

![](fig/nodal_delay_queue.svg){width=64%}

单跳延迟含首部处理、缓冲排队、传输 $L/R$ 与传播 $d/c$ 四项。流量强度 $\rho = La/R$ 逼近 1 时排队呈双曲攀升，耗尽缓冲区后触发尾部丢包。

## 单跳延迟与带宽延迟积定量计算

::: {.并排 left=55%}
```python
    pkt_bits = pkt_bytes * 8.0
    trans_ms = (pkt_bits / rate_bps) * 1000.0
    prop_ms = (dist_m / speed_mps) * 1000.0
    rho = (pkt_bits * arrival_pps) / rate_bps
    queue_ms = float("inf") if rho >= 1.0 else trans_ms * (rho / (1.0 - rho))
    total_ms = proc_ms + queue_ms + trans_ms + prop_ms
    bdp_bytes = (rate_bps * (2.0 * prop_ms / 1000.0)) / 8.0
```

10 Gbps 千公里光纤发 1500 字节包时，传输仅 1.2 微秒而单向传播达 5 毫秒，往返带宽延迟积达 12.5 MB。
:::

带宽延迟积 $\text{BDP} = R \times \text{RTT}$ 代表收到首比特确认前往返管道可容纳的在途数据量。传输层须维持至少一个带宽延迟积的未确认窗口以充盈高速管道。

## 二层交换机自学习与路由器广播域隔离

![](fig/switch_router_arp.svg){width=64%}

二层交换机入帧记录源硬件地址并向同广播域泛洪未知帧，路由器则终结广播边界。跨网通信借地址解析查询默认网关，源宿逻辑地址不变而帧硬件地址逐跳重写。

## 源地址自学习与虚网广播隔离实现

::: {.并排 left=55%}
```python
        self.mac_table[(vid, src_mac)] = (in_port, now_sec)
        if dst_mac != "ff:ff:ff:ff:ff:ff" and (vid, dst_mac) in self.mac_table:
            out_port, _ = self.mac_table[(vid, dst_mac)]
            return [] if out_port == in_port else [out_port]
        return sorted(p for p, v in self.port_vlans.items()
                      if v == vid and p != in_port)
```

交换机入帧即时登记源硬件地址、入端口与时刻，超 300 秒自动老化淘汰，并按 12 位虚网标识符将未知帧泛洪封闭在同虚网内。
:::

源地址自学习结合超时老化使交换机无需手工配置即可适应终端随时换口。IEEE 802.1Q 虚网标签切分独立广播域，跨虚网流量统一经三层路由转发。

## 无类别域间路由聚合与最长前缀匹配
<!-- 大纲 网际层编址、前缀查找与地址演进 -->

![](fig/cidr_trie_lpm.svg){width=64%}

无类别域间路由支持任意比特位切分前缀，将连续子网合并为单条聚合路由压缩主干表。聚合前缀与迁移明细子网并存时，按最长前缀匹配锁定最具体出口。

## 二进制前缀树与网络地址转换实现

::: {.并排 left=55%}
```python
        for shift in range(31, -1, -1):
            bit = (ip_int >> shift) & 1
            node = node[bit]
            if node is None:
                break
            if node[2] is not None:
                best = (node[2], node[3])
        return best
```

```python
        key = (proto, priv_ip, priv_port)
        if key not in self.out_map:
            mport = self.next_port
            self.next_port += 1
            self.out_map[key] = mport
            self.in_map[(proto, mport)] = (priv_ip, priv_port)
        return self.pub_ip, self.out_map[key]
```
:::

前缀树以至多 32 步比特分支完成百万级路由最长匹配查找。地址转换网关为内网连接分配互异公网映射端口加以消歧，同时默认拦截未登记的外部入站扫描。

## 网络地址端口转换与第六版定长首部演进

![](fig/nat_ipv6_header.svg){width=64%}

地址转换网关重写源私网地址与传输层端口实现多机共享单公网地址。第六版网际协议以 128 位地址恢复端到端直达，并凭 40 字节定长首部加速流水线转发。

## 交叉开关虚拟输出队列与赤字轮询调度
<!-- 大纲 路由器微架构与域内外路由协议 -->

![](fig/voq_crossbar_drr.svg){width=64%}

单先进先出输入队列因队头阻塞将交叉开关均匀流吞吐上限压制在 58.6%。输入端虚拟输出队列配合迭代匹配使吞吐逼近 100%，输出端赤字轮询按字节配额公平调度。

## 域内最短路径多路径分流与域间策略路由

![](fig/ospf_bgp_routing.svg){width=64%}

域内开放最短路径优先洪泛链路状态算最短路，根除距离向量的断链无穷计数。域间边界网关协议凭路径序列即时防环，并令商业对等与转接策略优先于物理跳数。

## 等价多路径哈希与边界网关策略选路实现

::: {.并排 left=55%}
```python
def select_bgp_route(local_as, candidates):
    """过滤含本 AS 号的环路通告，先按 LOCAL_PREF 降序、再按 AS_PATH 长度升序选路。"""
    loop_free = [r for r in candidates if local_as not in r["as_path"]]
    if not loop_free:
        return None
    return min(
        loop_free,
        key=lambda r: (-r["local_pref"], len(r["as_path"]), r["next_hop"]),
    )
```

```python
def ecmp_pick_next_hop(next_hops, flow_5tuple):
    """按五元组一致性哈希选取 ECMP 下一跳，保证同流保序且多流均衡分担。"""
    digest = hashlib.md5(repr(flow_5tuple).encode("utf-8")).digest()
    idx = int.from_bytes(digest[:4], "big") % len(next_hops)
    return next_hops[idx]
```
:::

脊叶网络按五元组一致性哈希分流，兼顾多条核心脊链路负载均衡与同连接严格保序。域间选路先剔除含本网编号的环路，再优先选择本地商业偏好更高的路径。
