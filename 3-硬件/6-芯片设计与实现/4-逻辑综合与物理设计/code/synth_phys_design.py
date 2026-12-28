"""3.6.4 逻辑综合与物理设计配套教学示意模型。

涵盖有向无环时序图（DAG）静态时序分析与 WNS/TNS 核算、跨组合逻辑寄存器重定时（Retiming）、
标准单元半周长线长（HPWL）评估与详细布局交换优化，以及考虑时钟偏斜的建立/保持时间缓冲器收敛。
"""
import math


def analyze_dag_sta(nodes, edges, clk_period_ps, t_cq_ps=50.0, t_setup_ps=40.0):
    """在组合逻辑有向无环图上正反向传播到达时间与要求时间，核算端点裕量、WNS 与 TNS。"""
    succ = {u: [] for u in nodes}
    pred = {u: [] for u in nodes}
    for u, v in edges:
        succ[u].append(v)
        pred[v].append(u)
    in_deg = {u: len(pred[u]) for u in nodes}
    queue, topo = [u for u, d in in_deg.items() if d == 0], []
    while queue:
        u = queue.pop(0)
        topo.append(u)
        for v in succ[u]:
            in_deg[v] -= 1
            if in_deg[v] == 0:
                queue.append(v)
    arrival, required = {}, {}
    for u in topo:
        arrival[u] = (t_cq_ps if not pred[u] else max(arrival[p] for p in pred[u])) + nodes[u]
    for u in reversed(topo):
        required[u] = (clk_period_ps - t_setup_ps) if not succ[u] else min(
            required[s] - nodes[s] for s in succ[u])
    slack = {u: round(required[u] - arrival[u], 2) for u in nodes}
    ep_slacks = {u: slack[u] for u in topo if not succ[u]}
    wns = min([0.0] + list(ep_slacks.values()))
    tns = sum(s for s in ep_slacks.values() if s < 0.0)
    return {"arrival": arrival, "required": required, "slack": slack,
            "endpoint_slacks": ep_slacks, "wns_ps": round(wns, 2), "tns_ps": round(tns, 2)}


def retime_pipeline_stages(blocks_ps, init_cuts, t_cq_ps=50.0, t_setup_ps=50.0):
    """在保持流水线级数不变的前提下，跨组合子块重定时触发器切分点以最小化最慢级周期。"""
    num_stages, n_blk = len(init_cuts) + 1, len(blocks_ps)

    def stage_delays(cuts):
        pts = [0] + list(cuts) + [n_blk]
        return [sum(blocks_ps[pts[i]:pts[i + 1]]) for i in range(len(pts) - 1)]

    dp = {(0, 0): (0.0, ())}
    for k in range(1, num_stages + 1):
        for j in range(k, n_blk - (num_stages - k) + 1):
            best = None
            for i in range(k - 1, j):
                if (k - 1, i) not in dp:
                    continue
                cand_max = max(dp[(k - 1, i)][0], sum(blocks_ps[i:j]))
                cand_cuts = dp[(k - 1, i)][1] + ((j,) if k < num_stages else ())
                if best is None or cand_max < best[0]:
                    best = (cand_max, cand_cuts)
            dp[(k, j)] = best
    init_d = stage_delays(init_cuts)
    opt_max, opt_cuts = dp[(num_stages, n_blk)]
    return {"init_stages_ps": init_d, "opt_cuts": list(opt_cuts),
            "init_period_ps": round(max(init_d) + t_cq_ps + t_setup_ps, 2),
            "opt_stages_ps": stage_delays(opt_cuts),
            "opt_period_ps": round(opt_max + t_cq_ps + t_setup_ps, 2)}


def compute_total_hpwl(coords, nets):
    """计算多引脚超图网表的总半周长线长（Half-Perimeter Wirelength，单位 um）。"""
    total = 0.0
    for net in nets:
        xs = [coords[cell][0] for cell in net]
        ys = [coords[cell][1] for cell in net]
        total += (max(xs) - min(xs)) + (max(ys) - min(ys))
    return round(total, 2)


def refine_placement_swaps(coords, nets):
    """在合法化标准单元站点上执行成对单元坐标交换的详细布局局部线长优化。"""
    cur, cells = dict(coords), sorted(coords.keys())
    cur_hpwl, swaps, improved = compute_total_hpwl(cur, nets), 0, True
    while improved:
        improved = False
        for i in range(len(cells)):
            for j in range(i + 1, len(cells)):
                c1, c2 = cells[i], cells[j]
                cur[c1], cur[c2] = cur[c2], cur[c1]
                cand_hpwl = compute_total_hpwl(cur, nets)
                if cand_hpwl < cur_hpwl - 1e-9:
                    cur_hpwl, swaps, improved = cand_hpwl, swaps + 1, True
                else:
                    cur[c1], cur[c2] = cur[c2], cur[c1]
    return {"coords": cur, "hpwl_um": cur_hpwl, "swaps": swaps}


def close_timing_with_hold_buffers(paths, clk_period_ps, buf_min_ps=22.0, buf_max_ps=38.0):
    """核验考虑时钟偏斜的建立与保持裕量，并在短路径插入延迟缓冲器实现双端时序收敛。"""
    results = []
    for p in paths:
        skew = p["skew_ps"]
        setup_pre = (clk_period_ps + skew) - (p["t_cq"] + p["t_comb_max"] + p["t_setup"])
        hold_pre = (p["t_cq"] + p["t_comb_min"]) - (p["t_hold"] + skew)
        n_buf = 0 if hold_pre >= 0.0 else math.ceil((-hold_pre) / buf_min_ps)
        setup_post, hold_post = setup_pre - n_buf * buf_max_ps, hold_pre + n_buf * buf_min_ps
        results.append({
            "name": p["name"], "n_buf": n_buf,
            "setup_pre_ps": round(setup_pre, 2), "hold_pre_ps": round(hold_pre, 2),
            "setup_post_ps": round(setup_post, 2), "hold_post_ps": round(hold_post, 2),
            "closed": setup_post >= 0.0 and hold_post >= 0.0,
        })
    return results
