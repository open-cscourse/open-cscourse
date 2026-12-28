"""4.2.2 传输层与套接字编程教学示意与回环套接字验证模型。"""
import socket
import struct
import threading


class RtoEstimator:
    """RFC 6298 自适应重传超时估算器（含 Jacobson/Karels 平滑与 Karn 消歧规则）。"""

    def __init__(self, clock_granularity=0.01, min_rto=0.20, max_rto=60.0):
        self.g = clock_granularity
        self.min_rto, self.max_rto = min_rto, max_rto
        self.srtt = None
        self.rttvar = None
        self.rto = 1.0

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

    def backoff_on_timeout(self):
        """Karn 规则指数退避，每次连续超时将当前 RTO 翻倍。"""
        self.rto = min(self.max_rto, self.rto * 2.0)
        return self.rto


def selective_repeat_transfer(payload, mss, window_bytes, drop_first_seqs):
    """按字节编址的流水线滑动窗口与 SACK 选择性重传端到端仿真。"""
    total = len(payload)
    snd_una, snd_nxt = 0, 0
    acked_ranges = set()
    dropped_once = set()
    rcv_nxt = 0
    rcv_buf = {}
    delivered = bytearray()
    tx_segments = 0
    retrans_segments = 0

    while snd_una < total:
        batch = []
        for seq in range(snd_una, min(total, snd_una + window_bytes), mss):
            end = min(total, seq + mss)
            if (seq, end) in acked_ranges:
                continue
            if seq >= snd_nxt or seq < snd_nxt:
                is_retx = seq < snd_nxt
                batch.append((seq, payload[seq:end], is_retx))
                if not is_retx:
                    snd_nxt = end
        for seq, chunk, is_retx in batch:
            tx_segments += 1
            if is_retx:
                retrans_segments += 1
            if seq in drop_first_seqs and seq not in dropped_once:
                dropped_once.add(seq)
                continue
            if seq >= rcv_nxt and seq not in rcv_buf:
                rcv_buf[seq] = chunk
            while rcv_nxt in rcv_buf:
                seg = rcv_buf.pop(rcv_nxt)
                delivered.extend(seg)
                rcv_nxt += len(seg)
        sack_blocks = sorted((s, s + len(c)) for s, c in rcv_buf.items())
        snd_una = rcv_nxt
        for s, e in sack_blocks:
            acked_ranges.add((s, e))

    return {
        "delivered": bytes(delivered),
        "tx_segments": tx_segments,
        "retrans_segments": retrans_segments,
    }


def simulate_aimd_vs_bbr(rounds=40, btl_bw_pkts=10, rt_prop_ms=40.0,
                         q_cap_pkts=30, rwnd_pkts=100):
    """对比丢包反馈型 AIMD（Reno）与模型驱动型 BBR 在深缓冲瓶颈链路上的吞吐及排队延迟。"""
    ms_per_q_pkt = rt_prop_ms / btl_bw_pkts
    # 1. 丢包反馈 Reno 仿真（慢启动指数增长 -> 拥塞避免线性加 1 -> 溢出丢包折半）
    cwnd, ssthresh = 2.0, 16.0
    reno_deliv, reno_rtts = [], []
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

    # 2. 模型驱动 BBR 仿真（追踪最大交付带宽与最小传播 RTT，将步调在途量锚定在 BDP）
    est_bw, est_rt = 1.0, 1e9
    gains = [1.25, 0.75, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
    bbr_deliv, bbr_rtts = [], []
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
        bbr_deliv.append(delivered)
        bbr_rtts.append(rtt_now)

    steady = slice(rounds // 2, rounds)
    return {
        "reno_avg_bw": round(sum(reno_deliv[steady]) / len(reno_deliv[steady]), 2),
        "reno_avg_rtt_ms": round(sum(reno_rtts[steady]) / len(reno_rtts[steady]), 2),
        "bbr_avg_bw": round(sum(bbr_deliv[steady]) / len(bbr_deliv[steady]), 2),
        "bbr_avg_rtt_ms": round(sum(bbr_rtts[steady]) / len(bbr_rtts[steady]), 2),
    }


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


def recv_frame(sock):
    """先精确读取 4 字节大端长度头，再按解析出的长度精确读取完整应用层帧载荷。"""
    (length,) = struct.unpack("!I", recv_exact(sock, 4))
    return recv_exact(sock, length)


def run_loopback_framing_demo(messages):
    """通过真实本地回环 TCP 套接字验证极端多包合并与碎片化拆包下的长度前缀分帧还原。"""
    received = []
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", 0))
    srv.listen(8)
    port = srv.getsockname()[1]

    def server_worker():
        conn, _ = srv.accept()
        with conn:
            for _ in range(len(messages)):
                received.append(recv_frame(conn))
        srv.close()

    th = threading.Thread(target=server_worker, daemon=True)
    th.start()

    cli = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    cli.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    cli.connect(("127.0.0.1", port))
    raw_stream = b"".join(struct.pack("!I", len(m)) + m for m in messages)
    # 故意先一次性合并写入前 29 字节（跨越帧边界粘连），随后按每次 3 字节极度碎片化拆包发送
    cli.sendall(raw_stream[:29])
    for off in range(29, len(raw_stream), 3):
        cli.sendall(raw_stream[off : off + 3])
    cli.shutdown(socket.SHUT_WR)
    cli.close()
    th.join(timeout=5.0)
    return received
