"""4.2.1 网络体系结构与网络层教学示意代码：延迟核算、二层自学习交换、前缀树 LPM、NAT 与 OSPF/BGP 路由。"""
import hashlib
import heapq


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


class LearningSwitch:
    """支持源 MAC 自学习、未知目的泛洪、超时老化与 VLAN 隔离的二层交换机模型。"""

    def __init__(self, port_vlans, aging_sec=300):
        self.port_vlans = dict(port_vlans)
        self.aging_sec = aging_sec
        self.mac_table = {}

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


def ipv4_to_int(ip_str):
    """将点分十进制 IPv4 字符串转换为 32 位无符号整数。"""
    val = 0
    for part in ip_str.split("."):
        val = (val << 8) | int(part)
    return val


class PrefixTrieRouter:
    """基于二进制前缀树（Binary Trie）实现无类域间路由最长前缀匹配（LPM）。"""

    def __init__(self):
        self.root = [None, None, None, 0]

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


class NatGateway:
    """维护私网地址端口与公网映射端口双向转换表的 NAT 边界网关模型。"""

    def __init__(self, pub_ip, start_port=40001):
        self.pub_ip = pub_ip
        self.next_port = start_port
        self.out_map = {}
        self.in_map = {}

    def translate_outbound(self, proto, priv_ip, priv_port):
        """将内网发出的 (协议, 私网 IP, 私网端口) 映射为 (公网 IP, 公网端口)。"""
        key = (proto, priv_ip, priv_port)
        if key not in self.out_map:
            mport = self.next_port
            self.next_port += 1
            self.out_map[key] = mport
            self.in_map[(proto, mport)] = (priv_ip, priv_port)
        return self.pub_ip, self.out_map[key]

    def translate_inbound(self, proto, dst_ip, mapped_port):
        """将公网回包的 (公网 IP, 映射端口) 还原为内网主机 (私网 IP, 私网端口)。"""
        if dst_ip != self.pub_ip:
            return None
        return self.in_map.get((proto, mapped_port))


def dijkstra_ecmp_next_hops(graph, src):
    """运行 Dijkstra 最短路算法，计算源节点到各目标的等价多路径下一跳集合。"""
    dist = {node: float("inf") for node in graph}
    first_hops = {node: set() for node in graph}
    dist[src] = 0
    pq = [(0, src)]
    while pq:
        d, u = heapq.heappop(pq)
        if d > dist[u]:
            continue
        for v, cost in graph[u].items():
            nd = d + cost
            hops = {v} if u == src else set(first_hops[u])
            if nd < dist[v]:
                dist[v] = nd
                first_hops[v] = hops
                heapq.heappush(pq, (nd, v))
            elif nd == dist[v]:
                first_hops[v].update(hops)
    return dist, {k: sorted(v) for k, v in first_hops.items()}


def ecmp_pick_next_hop(next_hops, flow_5tuple):
    """按五元组一致性哈希选取 ECMP 下一跳，保证同流保序且多流均衡分担。"""
    digest = hashlib.md5(repr(flow_5tuple).encode("utf-8")).digest()
    idx = int.from_bytes(digest[:4], "big") % len(next_hops)
    return next_hops[idx]


def select_bgp_route(local_as, candidates):
    """过滤含本 AS 号的环路通告，先按 LOCAL_PREF 降序、再按 AS_PATH 长度升序选路。"""
    loop_free = [r for r in candidates if local_as not in r["as_path"]]
    if not loop_free:
        return None
    return min(
        loop_free,
        key=lambda r: (-r["local_pref"], len(r["as_path"]), r["next_hop"]),
    )
