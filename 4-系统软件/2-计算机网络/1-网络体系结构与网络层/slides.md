# 网络体系结构与网络层

## 本节逻辑脉络与核心问题

<!-- 大纲 计算机网络概述 -->

![](fig/roadmap.svg){width=74%}

异构物理链路经分层封装连接百亿主机与智算节点。本节自底向上剖析统计复用分组交换与沙漏栈、以太网自学习与地址解析、CIDR 最长前缀匹配及域内外路由协议。

## 分组交换四维延迟分解与 IP 细腰沙漏栈

![](fig/packet_delay_hourglass.svg){width=72%}

单跳延迟含处理、排队、传输 $L/R$ 与传播 $d/c$ 四项，流量强度 $\rho = La/R \to 1$ 时排队非线性激增；IP 窄腰践行端到端原则，以无状态尽力转发屏蔽异构介质。

## 以太网成帧、源 MAC 自学习与 ARP 跨层解析

<!-- 大纲 链路层与局域网 -->

![](fig/l2_switch_arp.svg){width=71%}

以太网凭帧尾 CRC-32 检错丢弃坏帧；二层交换机在入帧时记录源 MAC、对未知目的在同 VLAN 内泛洪；ARP 借二层广播查询与单播应答打通三层 IP 与二层 MAC 映射。

## 单跳延迟核算与二层交换机自学习实现

::: {.并排 left=48%}
```python
def single_hop_delay_ms(pkt_bytes, rate_bps, dist_m, speed_mps, proc_ms, arrival_pps):
    """计算单跳传输与传播延迟、流量强度 rho 及往返带宽延迟积（字节）。"""
    pkt_bits = pkt_bytes * 8.0
    trans_ms = (pkt_bits / rate_bps) * 1000.0
    prop_ms = (dist_m / speed_mps) * 1000.0
    rho = (pkt_bits * arrival_pps) / rate_bps
    queue_ms = float("inf") if rho >= 1.0 else trans_ms * (rho / (1.0 - rho))
    total_ms = proc_ms + queue_ms + trans_ms + prop_ms
    bdp_bytes = (rate_bps * (2.0 * prop_ms / 1000.0)) / 8.0
    return round(total_ms, 4), round(rho, 4), int(round(bdp_bytes))
```

```python
    def forward_frame(self, in_port, src_mac, dst_mac, now_sec):
        """清理过期表项后学习源 MAC，返回本次帧应送往的出端口列表。"""
        vid = self.port_vlans[in_port]
        expired = [k for k, (_, ts) in self.mac_table.items()
                   if now_sec - ts > self.aging_sec]
        for k in expired:
            del self.mac_table[k]
        self.mac_table[(vid, src_mac)] = (in_port, now_sec)
        if dst_mac != "ff:ff:ff:ff:ff:ff" and (vid, dst_mac) in self.mac_table:
            out_port, _ = self.mac_table[(vid, dst_mac)]
            return [] if out_port == in_port else [out_port]
        return sorted(p for p, v in self.port_vlans.items()
                      if v == vid and p != in_port)
```
:::

带宽延迟积 $\text{BDP} = R \times \text{RTT}$ 决定填满长肥管道所需的在途窗口；交换机依靠超时老化与源地址自学习实现零手工配置的即插即用单播收敛。

## CIDR 前缀聚合、最长前缀匹配与 NAT 转换

<!-- 大纲 IP 编址 -->

![](fig/cidr_lpm_nat.svg){width=72%}

CIDR 可变长前缀聚合大幅压缩全球路由表，重叠前缀并存时按最长前缀匹配选定出口；NAT 改写源地址与端口缓解 IPv4 枯竭，IPv6 凭 128 位定长首部恢复端到端直达。

## 二进制前缀树最长前缀匹配（LPM）查找

::: {.并排 left=49%}
```python
    def insert(self, cidr, next_hop):
        """插入形如 '203.0.113.0/24' 的 CIDR 前缀及其下一跳接口。"""
        ip_part, plen_str = cidr.split("/")
        ip_int, plen = ipv4_to_int(ip_part), int(plen_str)
        node = self.root
        for shift in range(31, 31 - plen, -1):
            bit = (ip_int >> shift) & 1
            if node[bit] is None:
                node[bit] = [None, None, None, 0]
            node = node[bit]
        node[2], node[3] = next_hop, plen
```

```python
    def lookup(self, dst_ip):
        """按比特下行遍历前缀树，返回匹配位数最长的 (下一跳, 前缀长度)。"""
        ip_int = ipv4_to_int(dst_ip)
        node = self.root
        best = (node[2], node[3]) if node[2] is not None else (None, -1)
        for shift in range(31, -1, -1):
            bit = (ip_int >> shift) & 1
            node = node[bit]
            if node is None:
                break
            if node[2] is not None:
                best = (node[2], node[3])
        return best
```
:::

沿 32 位二进制前缀树自高向低逐比特分支，记录最后一次命中的有效下一跳，确保明细迁移子网 `/24` 精准覆盖外层宽泛聚合块 `/16`。

## NAT 边界网关双向地址与端口映射实现

::: {.并排 left=54%}
```python
    def translate_outbound(self, proto, priv_ip, priv_port):
        """将内网发出的 (协议, 私网 IP, 私网端口) 映射为 (公网 IP, 公网端口)。"""
        key = (proto, priv_ip, priv_port)
        if key not in self.out_map:
            mport = self.next_port
            self.next_port += 1
            self.out_map[key] = mport
            self.in_map[(proto, mport)] = (priv_ip, priv_port)
        return self.pub_ip, self.out_map[key]
```

```python
    def translate_inbound(self, proto, dst_ip, mapped_port):
        """将公网回包的 (公网 IP, 映射端口) 还原为内网主机 (私网 IP, 私网端口)。"""
        if dst_ip != self.pub_ip:
            return None
        return self.in_map.get((proto, mapped_port))
```
:::

多台私网主机即使碰巧选用相同本地源端口，NAT 网关也会分配互异的公网映射端口加以隔离，同时默认拦截表中无记录的未授权外部入站扫描。

## 数据与控制平面分离及域内 OSPF 与域间 BGP

<!-- 大纲 转发与路由 -->

![](fig/routing_ospf_bgp.svg){width=72%}

微秒级数据平面芯片按 FIB 线速转发，毫秒级控制平面计算路径；域内 OSPF 洪泛链路状态配合 Dijkstra 与 ECMP 分流，域间 BGP 凭 `AS_PATH` 防环并服从商业策略。

## ECMP 五元组哈希分流与 BGP 路径策略选路

::: {.并排 left=50%}
```python
def ecmp_pick_next_hop(next_hops, flow_5tuple):
    """按五元组一致性哈希选取 ECMP 下一跳，保证同流保序且多流均衡分担。"""
    digest = hashlib.md5(repr(flow_5tuple).encode("utf-8")).digest()
    idx = int.from_bytes(digest[:4], "big") % len(next_hops)
    return next_hops[idx]
```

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
:::

ECMP 按五元组哈希令同条连接固定走同一路径避免乱序；BGP 先剔除含本网编号的环路通告，再优先选取 `LOCAL_PREF` 更高的免费对等或客户路径。
