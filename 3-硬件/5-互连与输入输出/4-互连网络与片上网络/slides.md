# 互连网络与片上网络

## 本节逻辑脉络与核心问题

<!-- 大纲 互连拓扑与折叠布线 -->

![](fig/roadmap.svg){width=74%}

众核芯片以分段短导线数据包网络替代全局长连线与大交叉开关。本节依次剖析互连拓扑、虫孔流控与无死锁路由、虚通道路由器及无缓冲与服务质量。

## 互连拓扑四维指标与折叠环面布线

![](fig/topologies_folded.svg){width=68%}

节点度决定路由器面积，直径决定最坏跳数，对分带宽框定均匀流量上限；折叠环面通过奇偶交错排布把首尾长回环线压缩至 `2` 倍模块间距。

## 典型拓扑对分容量与跨距定量核算

```python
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
```

在 `64` 核规模下，折叠环面将网格直径从 `14` 跳减至 `8` 跳、对分通道翻倍至 `32` 条，并将最长导线跨距从 `7L` 压缩至 `2L`。

## 虫孔交换信用流控与通道依赖破环

<!-- 大纲 虫孔交换与无死锁路由 -->

![](fig/wormhole_deadlock.svg){width=66%}

虫孔交换以微片级浅缓冲达成加性流水低延迟，受阻时跨多跳原地占线；XY 维序路由与西向优先转弯模型通过裁剪转弯打破通道依赖图闭环。

## 零负载流水延迟与通道依赖环路判定

::: {.并排 left=52%}
```python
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
```

```python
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
```
:::

跨 `6` 跳传 `16` 微片包时虫孔延迟由 `108` 拍降至 `33` 拍且缓冲仅需 `4` 微片；西向优先保留 `6` 种转弯仍严格无环。

## 虚通道路由器五级流水与去队头阻塞

<!-- 大纲 虚通道路由器微结构 -->

![](fig/router_vc_pipeline.svg){width=67%}

前瞻路由与投机开关仲裁将五级流水压至 `2` 拍过站；多虚通道时分复用物理线消除单 FIFO 队头阻塞，并按虚拟网络隔离一致性协议死锁。

## 多虚通道开关仲裁与吞吐跃升验证

```python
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
```

东口拥塞而北口畅通时，双虚通道将活跃期吞吐从 `0.50` 提升至 `0.8333` 微片每拍，北向无拥塞包平均延迟由 `23.5` 拍降至 `1.0` 拍。

## 无缓冲热土豆偏转与异构端到端服务质量

<!-- 大纲 无缓冲偏转与异构 QoS -->

![](fig/deflection_qos.svg){width=68%}

无缓冲偏转砍掉输入队列省面积漏电，借周期轮转黄金数据包消除活锁；异构 SoC 依靠源端令牌桶、快车道虚通道与主存协同保障服务质量。

## 黄金数据包偏转选路与源端令牌桶调度

::: {.并排 left=55%}
```python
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
```

```python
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
```
:::

落败微片偏转绕行达成零缓冲零丢包；源端令牌桶配优先级虚通道将 CPU 最坏缺失排队从 `43` 拍压回 `1` 拍。
