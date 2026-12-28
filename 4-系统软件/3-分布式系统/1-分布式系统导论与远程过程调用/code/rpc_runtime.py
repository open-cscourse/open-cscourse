"""4.3.1 分布式系统导论与远程过程调用教学示意与协议仿真实现。"""
import random
import struct

WIRE_VARINT = 0
WIRE_LEN = 2
MASK64 = (1 << 64) - 1


def zigzag_decode(z):
    """将 ZigZag 无符号整数还原为有符号整数。"""
    return (z >> 1) ^ -(z & 1)


def decode_varint(buf, pos=0):
    """从字节缓冲区偏移 pos 解码变长整数，返回 (数值, 新偏移)。"""
    val, shift = 0, 0
    while True:
        if pos >= len(buf):
            raise EOFError("truncated varint")
        b = buf[pos]
        pos += 1
        val |= (b & 0x7F) << shift
        if not (b & 0x80):
            return val, pos
        shift += 7
        if shift >= 70:
            raise ValueError("varint overflow")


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


def decode_tlv_message(buf, schema, reserved_numbers=()):
    """按已知 schema 解码 TLV 字节流；未知字段按 wire_type 精确切片保留以实现向前兼容。"""
    pos = 0
    decoded = {}
    unknown = bytearray()
    reserved_set = set(reserved_numbers)
    while pos < len(buf):
        field_start = pos
        tag, pos = decode_varint(buf, pos)
        fno, wtype = tag >> 3, tag & 0x07
        if fno in reserved_set:
            raise ValueError(f"field number {fno} is reserved and must not be reused")
        if wtype == WIRE_VARINT:
            raw_val, pos = decode_varint(buf, pos)
        elif wtype == WIRE_LEN:
            length, pos = decode_varint(buf, pos)
            if pos + length > len(buf):
                raise EOFError("truncated length-delimited field")
            raw_val = buf[pos : pos + length]
            pos += length
        else:
            raise ValueError(f"unsupported wire_type {wtype}")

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


def encode_tlv_message(fields, schema, unknown_raw=b""):
    """按模式驱动 TLV（Tag-Length-Value）编码字段字典，并追加保留的未知字段原字节。

    schema 形如 {field_no: ("name", "uint"|"sint"|"str")}。
    """
    name_to_spec = {name: (fno, ftype) for fno, (name, ftype) in schema.items()}
    out = bytearray()
    for name, value in fields.items():
        if value is None or name not in name_to_spec:
            continue
        fno, ftype = name_to_spec[name]
        if ftype in ("uint", "sint"):
            tag = (fno << 3) | WIRE_VARINT
            raw_int = zigzag_encode(value) if ftype == "sint" else int(value)
            out.extend(encode_varint(tag))
            out.extend(encode_varint(raw_int))
        elif ftype == "str":
            payload = value.encode("utf-8") if isinstance(value, str) else bytes(value)
            tag = (fno << 3) | WIRE_LEN
            out.extend(encode_varint(tag))
            out.extend(encode_varint(len(payload)))
            out.extend(payload)
        else:
            raise ValueError(f"unsupported type {ftype}")
    out.extend(unknown_raw)
    return bytes(out)


class DedupAccountServer:
    """支持崩溃恢复日志（WAL）与滑动窗口幂等去重表的 RPC 服务端状态机仿真。"""

    def __init__(self, initial_balances, enable_dedup=True, wal_log=None):
        self.enable_dedup = enable_dedup
        self.wal_log = wal_log if wal_log is not None else []
        self._init_snapshot = dict(initial_balances)
        self.balances = dict(initial_balances)
        self.dedup_cache = {}   # (client_id, seq) -> result
        self.trimmed_seq = {}   # client_id -> max_trimmed_seq
        self._replay_wal()

    def _replay_wal(self):
        """节点崩溃重启后重放持久化预写日志，同时恢复账户余额与幂等去重表。"""
        self.balances = dict(self._init_snapshot)
        self.dedup_cache.clear()
        self.trimmed_seq.clear()
        for entry in self.wal_log:
            cid, seq, ack, acct, op, val, res = entry
            if cid is not None:
                self._trim_client_window(cid, ack)
                self.dedup_cache[(cid, seq)] = res
            self.balances[acct] = res

    def _trim_client_window(self, client_id, ack_seq):
        """根据客户端捎带确认的 ack_seq 裁剪已收妥的历史去重项，防止去重表无限膨胀。"""
        prev = self.trimmed_seq.get(client_id, 0)
        if ack_seq > prev:
            for s in range(prev + 1, ack_seq + 1):
                self.dedup_cache.pop((client_id, s), None)
            self.trimmed_seq[client_id] = ack_seq

    def handle_rpc(self, client_id, seq, ack_seq, op, acct, amount):
        """处理客户端 RPC 请求，对比无去重（至少一次）与滑动窗口幂等去重（至多一次执行）。"""
        if self.enable_dedup:
            self._trim_client_window(client_id, ack_seq)
            if seq <= self.trimmed_seq.get(client_id, 0):
                raise RuntimeError(f"stale duplicate seq={seq} already trimmed")
            if (client_id, seq) in self.dedup_cache:
                return self.dedup_cache[(client_id, seq)]

        if op == "deduct":
            new_bal = self.balances[acct] - amount
        elif op == "put_balance":
            new_bal = amount
        else:
            raise ValueError(f"unknown op {op}")

        # 将业务状态变更与去重记录放入同一笔本地持久化原子日志提交
        self.balances[acct] = new_bal
        cid_key = client_id if self.enable_dedup else None
        if self.enable_dedup:
            self.dedup_cache[(client_id, seq)] = new_bal
        self.wal_log.append((cid_key, seq, ack_seq, acct, op, amount, new_bal))
        return new_bal


def call_over_lossy_channel(
    server, client_id, seq, ack_seq, op, acct, amount,
    drop_req_attempts=(), drop_resp_attempts=(), max_attempts=5
):
    """在可能丢弃去程请求或回程响应的不可靠信道上执行客户端超时重试。"""
    for attempt in range(1, max_attempts + 1):
        if attempt in drop_req_attempts:
            continue  # 真相 A 去程丢包，服务端未执行，客户端超时进入下一轮重传
        res = server.handle_rpc(client_id, seq, ack_seq, op, acct, amount)
        if attempt in drop_resp_attempts:
            continue  # 真相 B 服务端已执行但回包丢失，客户端同样观测到超时并重传
        return res, attempt
    raise TimeoutError("rpc retries exhausted")


class MultiplexClientChannel:
    """基于单条字节流长连接的长度前缀分帧与 request_id 乱序多路复用匹配器。"""

    def __init__(self):
        self._next_id = 1
        self.pending = {}  # request_id -> dict(method=..., response=None)
        self.wire_tx = bytearray()

    def send_request(self, method, payload_bytes):
        """分配递增 request_id，封装 [4B 总长][4B req_id][载荷] 帧并登记挂起表。"""
        req_id = self._next_id
        self._next_id += 1
        body = struct.pack("!I", req_id) + payload_bytes
        self.wire_tx.extend(struct.pack("!I", len(body)) + body)
        self.pending[req_id] = {"method": method, "done": False, "result": None}
        return req_id

    def on_wire_bytes_received(self, rx_stream_bytes):
        """从单条连接接收乱序返回的响应字节流，拆帧后按 request_id 精确唤醒对应请求。"""
        pos = 0
        completed_order = []
        while pos < len(rx_stream_bytes):
            (frame_len,) = struct.unpack("!I", rx_stream_bytes[pos : pos + 4])
            pos += 4
            (req_id,) = struct.unpack("!I", rx_stream_bytes[pos : pos + 4])
            resp_payload = rx_stream_bytes[pos + 4 : pos + frame_len]
            pos += frame_len
            slot = self.pending[req_id]
            slot["done"] = True
            slot["result"] = resp_payload
            completed_order.append(req_id)
        return completed_order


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


def pack_response_frame(req_id, resp_bytes):
    """服务端将处理完毕的响应连同原始 request_id 封装为长度前缀二进制帧。"""
    body = struct.pack("!I", req_id) + resp_bytes
    return struct.pack("!I", len(body)) + body


def pick_p2c_backend(backends, rng=random):
    """二选一最少未决请求负载均衡（Power of Two Choices），规避慢节点队列堆积。"""
    healthy = [b for b in backends if b["healthy"]]
    if not healthy:
        raise RuntimeError("no healthy backend available")
    if len(healthy) == 1:
        return healthy[0]
    c1, c2 = rng.sample(healthy, 2)
    return c1 if c1["inflight"] <= c2["inflight"] else c2


def full_jitter_backoff_ms(attempt, base_ms=20.0, cap_ms=640.0, rng=random):
    """全抖动指数退避采样，在 [0, min(cap, base * 2^attempt)] 内均匀随机打散重试洪峰。"""
    upper = min(cap_ms, base_ms * (2 ** attempt))
    return rng.uniform(0.0, upper)
