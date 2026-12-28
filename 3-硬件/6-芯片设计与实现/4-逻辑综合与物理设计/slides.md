# 逻辑综合与物理设计

## 本节逻辑脉络与后端核心追问

<!-- 大纲 可综合子集与综合流程 -->

![](fig/roadmap.svg){width=74%}

功能冻结的可综合 RTL 经三阶段综合映射为标准单元网表，再经布图供电、两步布局、时钟树与布线签核闭环转化为可制造硅片版图。

## 可综合 RTL 子集与三阶段综合流水线

![](fig/synthesis_pipeline.svg){width=68%}

硬件仅落地边沿触发与定界空间展开子集；综合器读取 RTL、SDC 约束与 `.lib` 库，依次完成 GTECH 翻译、AIG 化简与标准单元映射。

## 算术微结构权衡、重定时与早期 PPA

<!-- 大纲 综合优化与早期 PPA -->

![](fig/datapath_and_retiming.svg){width=68%}

加法器随周期约束在 `RCA` 与前缀树间沿帕累托前沿切换；门控时钟消除空闲翻转，物理综合弥补传统线负载模型的空间坐标缺失。

## 跨组合逻辑寄存器重定时均衡流水级

::: {.并排 left=48%}
```python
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
```

```python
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
```
:::

内部触发器从切分点 `[3, 5]` 前移至 `[2, 4]` 后，最慢级由 `450 ps` 降至 `300 ps`，周期从 `550 ps` 缩至 `400 ps`。

## 组合时序图正反向传播与 WNS / TNS

::: {.并排 left=48%}
```python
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
```

```python
    for u in reversed(topo):
        required[u] = (clk_period_ps - t_setup_ps) if not succ[u] else min(
            required[s] - nodes[s] for s in succ[u])
    slack = {u: round(required[u] - arrival[u], 2) for u in nodes}
    ep_slacks = {u: slack[u] for u in topo if not succ[u]}
    wns = min([0.0] + list(ep_slacks.values()))
    tns = sum(s for s in ep_slacks.values() if s < 0.0)
    return {"arrival": arrival, "required": required, "slack": slack,
            "endpoint_slacks": ep_slacks, "wns_ps": round(wns, 2), "tns_ps": round(tns, 2)}
```
:::

`WNS = -70.0 ps` 标定最慢单路径主频缺口，而 `TNS = -100.0 ps` 累加全部违例端点负裕量以衡量违例广度。

## 布图规划、供电网格与两步标准单元布局

<!-- 大纲 布图供电与单元布局 -->

![](fig/floorplan_pdn_placement.svg){width=67%}

SRAM 硬宏贴边摆放并设 `Halo` 保护圈留出中央走线通途；顶层厚金属正交供电网压低电压降与电迁移，两步布局极小化半周长线长。

## 超图半周长线长与详细布局成对交换

::: {.并排 left=43%}
```python
def compute_total_hpwl(coords, nets):
    """计算多引脚超图网表的总半周长线长（Half-Perimeter Wirelength，单位 um）。"""
    total = 0.0
    for net in nets:
        xs = [coords[cell][0] for cell in net]
        ys = [coords[cell][1] for cell in net]
        total += (max(xs) - min(xs)) + (max(ys) - min(ys))
    return round(total, 2)
```

```python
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
```
:::

合法化消除单元重叠后，详细布局经 `3` 次成对站点交换将 `6` 单元超图总 `HPWL` 由 `27.2 um` 降至 `17.6 um`。

## 时钟树综合、两步布线与开源 EDA 生态

<!-- 大纲 时钟布线与开源生态 -->

![](fig/cts_routing_sta_openeda.svg){width=67%}

对称时钟树对齐各叶触发器插入延迟以严控时钟偏斜；`Yosys + OpenROAD` 配合开源 `130 nm` PDK 打通全自动 RTL 到 GDSII 敏捷流片。

## 时钟偏斜双刃剑与保持违例缓冲器收敛

```python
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
```

`+30 ps` 正偏斜助长路径建立裕量转正为 `+10.0 ps`，短路径保持违例分别插入 `1` 颗与 `2` 颗延迟缓冲器实现双端收敛。
