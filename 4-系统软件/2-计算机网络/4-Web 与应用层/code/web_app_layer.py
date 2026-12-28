"""4.2.4 Web 与应用层教学示意代码（分层 DNS 缓存解析、HTTP 队头阻塞仿真、SSE 流式解析与 CDN 条件缓存）。"""


class IterativeDnsResolver:
    """支持三级 NS 授权迭代追踪、CNAME 别名间接层与 TTL 缓存截断的解析器仿真。"""

    def __init__(self, root_zone, zones):
        self.root_zone = root_zone
        self.zones = zones
        self.cache = {}  # (name, rtype) -> (val, expire_at)

    def _get_cached(self, key, now_s):
        entry = self.cache.get(key)
        if entry is not None and now_s < entry[1]:
            return entry[0]
        return None

    def resolve_a(self, qname, now_s=0.0, max_hops=8):
        """解析域名对应的 IPv4 地址，返回 (ip, 网络查询次数)。"""
        queries = 0
        target = qname.rstrip(".")
        for _ in range(max_hops):
            cached_a = self._get_cached((target, "A"), now_s)
            if cached_a is not None:
                return cached_a, queries
            cached_cname = self._get_cached((target, "CNAME"), now_s)
            if cached_cname is not None:
                target = cached_cname
                continue
            labels = target.split(".")
            tld = labels[-1]
            domain = ".".join(labels[-2:])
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
            raise KeyError(f"NXDOMAIN for {target}")
        raise RuntimeError("CNAME loop or max hops exceeded")


def simulate_http_hol_blocking(stream_chunks, rtt_ms=40.0, tx_ms=2.0, lost_pkt_indices=()):
    """对比 HTTP/1.1 串行连接、HTTP/2 单 TCP 多路复用与 HTTP/3 QUIC 独立流每流完成时间。"""
    lost_set = set(lost_pkt_indices)

    # 1. HTTP/1.1 单条持久连接（TCP + TLS 1.3 建连 2 RTT，应用层按请求顺序串行响应）
    h1_done = {}
    t_cursor = 2.0 * rtt_ms + 0.5 * rtt_ms
    pkt_seq = 0
    for sid, n_chunks in enumerate(stream_chunks):
        extra_retx = 0.0
        for _ in range(n_chunks):
            t_cursor += tx_ms
            if pkt_seq in lost_set:
                extra_retx = rtt_ms
            pkt_seq += 1
        t_cursor += extra_retx
        h1_done[sid] = round(t_cursor + 0.5 * rtt_ms, 2)

    # 2. HTTP/2 与 HTTP/3 按轮询交错打包各流分块帧
    frames = []
    max_c = max(stream_chunks)
    for c_idx in range(max_c):
        for sid, n_chunks in enumerate(stream_chunks):
            if c_idx < n_chunks:
                frames.append((sid, c_idx == n_chunks - 1))

    # HTTP/2（建连 2 RTT，共享单一内核 TCP 字节流，任一前序包丢失会冻结后续所有流的交付）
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

    # HTTP/3 QUIC（融合握手建连 1 RTT，按流独立重传重组，单流丢包绝不冻结其他并发流）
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

    return {"h1_ms": h1_done, "h2_ms": h2_done, "h3_ms": h3_done}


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


def parse_sse_stream(byte_chunks):
    """在任意碎片化到达的字节块流上增量解析 SSE 事件（兼容多字节 UTF-8 跨块切分）。"""
    raw_buf = bytearray()
    events = []
    for chunk in byte_chunks:
        raw_buf.extend(chunk)
        while True:
            sep_idx = raw_buf.find(b"\n\n")
            if sep_idx == -1:
                break
            block = bytes(raw_buf[:sep_idx]).decode("utf-8")
            del raw_buf[: sep_idx + 2]
            ev_type, ev_id, data_lines = "message", None, []
            for line in block.split("\n"):
                if not line or line.startswith(":"):
                    continue
                field, _, val = line.partition(":")
                val = val[1:] if val.startswith(" ") else val
                if field == "event":
                    ev_type = val
                elif field == "id":
                    ev_id = val
                elif field == "data":
                    data_lines.append(val)
            if data_lines:
                events.append((ev_type, "\n".join(data_lines), ev_id))
    return events


class OriginServer:
    """带版本实体标签 ETag 与 Cache-Control 保鲜策略的模拟源站。"""

    def __init__(self):
        self.store = {}  # path -> (body_bytes, etag, max_age)

    def put_resource(self, path, body_bytes, etag, max_age=60):
        self.store[path] = (body_bytes, etag, max_age)

    def handle_get(self, path, if_none_match=None):
        body, etag, max_age = self.store[path]
        headers = {"ETag": etag, "Cache-Control": f"public, max-age={max_age}"}
        if if_none_match == etag:
            return 304, b"", headers
        return 200, body, headers


class EdgeCdnCache:
    """支持 max-age 本地保鲜命中与 If-None-Match 304 条件回源续期的边缘 CDN 节点。"""

    def __init__(self, origin):
        self.origin = origin
        self.entries = {}  # path -> {"body": bytes, "etag": str, "expire_at": float}
        self.origin_body_bytes = 0

    def _parse_max_age(self, cc_header):
        for part in cc_header.split(","):
            part = part.strip()
            if part.startswith("max-age="):
                return int(part.split("=", 1)[1])
        return 0

    def fetch(self, path, now_s):
        """处理客户端读请求，返回 (响应字节, 缓存路径状态标签)。"""
        hit = self.entries.get(path)
        if hit is not None and now_s < hit["expire_at"]:
            return hit["body"], "EDGE_HIT"

        inm = hit["etag"] if hit is not None else None
        status, body, hdrs = self.origin.handle_get(path, if_none_match=inm)
        max_age = self._parse_max_age(hdrs.get("Cache-Control", ""))
        if status == 304 and hit is not None:
            hit["expire_at"] = now_s + max_age
            return hit["body"], "REVALIDATED_304"

        self.origin_body_bytes += len(body)
        self.entries[path] = {
            "body": body,
            "etag": hdrs["ETag"],
            "expire_at": now_s + max_age,
        }
        return body, "ORIGIN_200"
