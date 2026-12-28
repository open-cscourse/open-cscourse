"""3.5.4 互连网络与片上网络教学示意与周期级仿真模型（纯 Python 标准库）。"""
import collections
import math


def analyze_topology(kind, n_nodes):
    """定量计算典型互连拓扑的节点度、直径、单向对分通道数、均匀流量单核上限与最长跨距。"""
    if kind == "ring":
        deg, diam, bi_links, max_span = 2, n_nodes // 2, 2, 1
    elif kind in ("mesh2d", "torus2d", "folded_torus2d"):
        k = int(math.isqrt(n_nodes))
        assert k * k == n_nodes
        if kind == "mesh2d":
            deg, diam, bi_links, max_span = 4, 2 * (k - 1), k, 1
        elif kind == "torus2d":
            deg, diam, bi_links, max_span = 4, 2 * (k // 2), 2 * k, k - 1
        else:
            deg, diam, bi_links, max_span = 4, 2 * (k // 2), 2 * k, 2
    elif kind == "hypercube":
        dim = int(round(math.log2(n_nodes)))
        assert (1 << dim) == n_nodes
        deg, diam, bi_links, max_span = dim, dim, n_nodes // 2, n_nodes // 2
    elif kind == "cmesh2d_4x":
        routers = n_nodes // 4
        k = int(math.isqrt(routers))
        assert 4 * k * k == n_nodes
        deg, diam, bi_links, max_span = 4 + 4, 2 * (k - 1), k, 2
    else:
        raise ValueError(f"unknown topology {kind}")
    uni_bisection = 2 * bi_links
    uniform_cap = min(1.0, round(2.0 * uni_bisection / n_nodes, 4))
    return {
        "degree": deg, "diameter": diam, "bisection_bi_links": bi_links,
        "bisection_uni_channels": uni_bisection, "uniform_cap_flits": uniform_cap,
        "max_wire_span": max_span,
    }


def zero_load_latency_and_credits(hops, packet_bits, flit_bits=128,
                                  t_router=2, t_link=1, credit_rt_cycles=4):
    """对比存储转发、虚切通与虫孔交换的零负载延迟拍数及端口最小无泡缓冲微片深度。"""
    num_flits = (packet_bits + flit_bits - 1) // flit_bits
    saf_cycles = hops * (t_router + num_flits * t_link)
    pipelined_cycles = hops * (t_router + t_link) + (num_flits - 1) * t_link
    return {
        "num_flits": num_flits,
        "saf_cycles": saf_cycles,
        "vct_cycles": pipelined_cycles,
        "wormhole_cycles": pipelined_cycles,
        "saf_min_buf_flits": num_flits,
        "vct_min_buf_flits": num_flits,
        "wormhole_min_buf_flits": max(1, credit_rt_cycles),
    }


def has_cdg_cycle(width, height, allowed_turns):
    """在二维网格上构造通道依赖图（CDG），通过拓扑排序检验给定转弯集合是否存在环形死锁。"""
    dirs = {"E": (1, 0), "W": (-1, 0), "N": (0, 1), "S": (0, -1)}
    opp = {"E": "W", "W": "E", "N": "S", "S": "N"}
    channels = []
    out_map, in_map = collections.defaultdict(list), collections.defaultdict(list)
    for x in range(width):
        for y in range(height):
            for d, (dx, dy) in dirs.items():
                nx, ny = x + dx, y + dy
                if 0 <= nx < width and 0 <= ny < height:
                    ch = ((x, y), (nx, ny), d)
                    channels.append(ch)
                    out_map[(x, y)].append(ch)
                    in_map[(nx, ny)].append(ch)
    adj = {ch: [] for ch in channels}
    indeg = {ch: 0 for ch in channels}
    for node in list(in_map.keys()):
        for c_in in in_map[node]:
            for c_out in out_map[node]:
                d_in, d_out = c_in[2], c_out[2]
                if d_out == opp[d_in]:
                    continue
                if d_in == d_out or (d_in, d_out) in allowed_turns:
                    adj[c_in].append(c_out)
                    indeg[c_out] += 1
    q = collections.deque(ch for ch, deg in indeg.items() if deg == 0)
    visited = 0
    while q:
        u = q.popleft()
        visited += 1
        for v in adj[u]:
            indeg[v] -= 1
            if indeg[v] == 0:
                q.append(v)
    return visited < len(channels)


def simulate_hol_vs_vc(dest_stream, num_vcs=1, east_period=6):
    """对比单 FIFO 队头阻塞与多虚通道（VC）共享物理链路时的活跃期吞吐及北向无拥塞包延迟。"""
    vcs = [collections.deque() for _ in range(num_vcs)]
    active_window = len(dest_stream)
    stream_idx, cycle, rr_ptr = 0, 0, 0
    active_done, north_latencies = 0, []
    while stream_idx < active_window or any(vcs):
        if stream_idx < active_window:
            dst = dest_stream[stream_idx]
            target_vc = 0 if (num_vcs == 1 or dst == "E") else 1
            vcs[target_vc].append((dst, cycle))
            stream_idx += 1
        east_ready = (cycle % east_period) == 0
        for offset in range(num_vcs):
            vid = (rr_ptr + offset) % num_vcs
            if not vcs[vid]:
                continue
            dst, t_in = vcs[vid][0]
            if dst == "N" or (dst == "E" and east_ready):
                vcs[vid].popleft()
                if cycle < active_window:
                    active_done += 1
                if dst == "N":
                    north_latencies.append(cycle - t_in + 1)
                rr_ptr = (vid + 1) % num_vcs
                break
        cycle += 1
    return {
        "total_cycles": cycle,
        "throughput_flits_per_cycle": round(active_done / active_window, 4),
        "north_avg_latency": round(sum(north_latencies) / max(1, len(north_latencies)), 2),
    }


def simulate_protocol_vn_isolation(num_pairs=4, buf_cap=2):
    """验证请求与响应共用单队列引发的协议级互锁死锁，以及双虚拟网络（VN）隔离消解死锁。"""
    def run_mode(isolated_vn):
        req_to_mem = collections.deque(["REQ"] * buf_cap)
        mem_resp_pending = num_pairs - buf_cap
        net_out_q = collections.deque(["REQ"] * buf_cap) if not isolated_vn else collections.deque()
        resp_vn_q = collections.deque()
        delivered_resp = 0
        for _ in range(32):
            progressed = False
            if isolated_vn:
                while resp_vn_q:
                    resp_vn_q.popleft()
                    delivered_resp += 1
                    progressed = True
                if mem_resp_pending > 0:
                    resp_vn_q.append("RESP")
                    mem_resp_pending -= 1
                    progressed = True
                elif req_to_mem:
                    req_to_mem.popleft()
                    mem_resp_pending += 1
                    progressed = True
            else:
                # 单共享队列队头被待注入内存的 REQ 占满，而内存须先发完积压 RESP 才腾出槽位接新 REQ
                if net_out_q and net_out_q[0] == "RESP":
                    net_out_q.popleft()
                    delivered_resp += 1
                    progressed = True
                if mem_resp_pending > 0 and len(net_out_q) < buf_cap:
                    net_out_q.append("RESP")
                    mem_resp_pending -= 1
                    progressed = True
                if mem_resp_pending == 0 and req_to_mem:
                    req_to_mem.popleft()
                    mem_resp_pending += 1
                    progressed = True
            if not progressed:
                break
        return delivered_resp == num_pairs
    return {"shared_queue_completed": run_mode(False), "isolated_vn_completed": run_mode(True)}


def simulate_bufferless_deflection(grid_k, injections, use_golden=True, max_cycles=120):
    """仿真二维网格无缓冲热土豆偏转路由与 CHIPPER 黄金数据包轮转防活锁机制。"""
    dirs = [("E", 1, 0), ("W", -1, 0), ("N", 0, 1), ("S", 0, -1)]
    pending = collections.deque(sorted(injections, key=lambda item: item[0]))
    total_pkts = len(injections)
    epoch_len = 2 * (grid_k - 1) + 2
    in_flight = []
    delivered = {}
    deflections = 0
    for cyc in range(max_cycles):
        golden_pid = (cyc // epoch_len) % max(1, total_pkts) if use_golden else -1
        at_router = collections.defaultdict(list)
        for flit in in_flight:
            if (flit["x"], flit["y"]) == flit["dst"]:
                delivered[flit["pid"]] = cyc - flit["t0"]
            else:
                at_router[(flit["x"], flit["y"])].append(flit)
        while pending and pending[0][0] <= cyc:
            t0, pid, src, dst = pending.popleft()
            if len(at_router[src]) < 4:
                at_router[src].append({"pid": pid, "x": src[0], "y": src[1], "dst": dst, "t0": t0})
            else:
                pending.appendleft((cyc + 1, pid, src, dst))
                break
        if len(delivered) == total_pkts:
            break
        next_flight = []
        for (rx, ry), flits in at_router.items():
            flits.sort(key=lambda f: (0 if f["pid"] == golden_pid else 1, f["t0"], f["pid"]))
            used_ports = set()
            for f in flits:
                cur_dist = abs(f["dst"][0] - rx) + abs(f["dst"][1] - ry)
                valid, productive = [], []
                for name, dx, dy in dirs:
                    nx, ny = rx + dx, ry + dy
                    if 0 <= nx < grid_k and 0 <= ny < grid_k and name not in used_ports:
                        valid.append((name, nx, ny))
                        if abs(f["dst"][0] - nx) + abs(f["dst"][1] - ny) < cur_dist:
                            productive.append((name, nx, ny))
                chosen = productive[0] if productive else valid[0]
                if not productive:
                    deflections += 1
                used_ports.add(chosen[0])
                next_flight.append({**f, "x": chosen[1], "y": chosen[2]})
        in_flight = next_flight
    return {
        "delivered_count": len(delivered),
        "deflections": deflections,
        "max_latency": max(delivered.values()) if delivered else -1,
    }


def simulate_hetero_qos(total_cycles=80, enable_qos=True, bucket_rate=0.65, bucket_burst=3.0):
    """对比异构 SoC 中开启源端令牌桶限流与优先级虚通道前后，CPU 缺失延迟与 GPU 吞吐表现。"""
    cpu_q, gpu_ni_q, gpu_vc_q = collections.deque(), collections.deque(), collections.deque()
    tokens = bucket_burst
    cpu_lats, gpu_done = [], 0
    for cyc in range(total_cycles):
        if cyc % 8 == 4:
            cpu_q.append(cyc)
        if cyc < 40:
            gpu_ni_q.extend([cyc, cyc])
        if enable_qos:
            tokens = min(bucket_burst, tokens + bucket_rate)
            while gpu_ni_q and tokens >= 1.0:
                gpu_vc_q.append(gpu_ni_q.popleft())
                tokens -= 1.0
            if cpu_q:
                cpu_lats.append(cyc - cpu_q.popleft() + 1)
            elif gpu_vc_q:
                gpu_vc_q.popleft()
                gpu_done += 1
        else:
            while gpu_ni_q:
                gpu_vc_q.append(gpu_ni_q.popleft())
            take_cpu = bool(cpu_q) and (not gpu_vc_q or cpu_q[0] < gpu_vc_q[0])
            if take_cpu:
                cpu_lats.append(cyc - cpu_q.popleft() + 1)
            elif gpu_vc_q:
                gpu_vc_q.popleft()
                gpu_done += 1
    return {
        "cpu_avg_lat": round(sum(cpu_lats) / max(1, len(cpu_lats)), 2),
        "cpu_max_lat": max(cpu_lats) if cpu_lats else 0,
        "gpu_flits_served": gpu_done,
    }
