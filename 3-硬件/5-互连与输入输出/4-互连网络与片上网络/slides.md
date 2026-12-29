# 互连网络与片上网络

## 众核扩展墙与互连网络拓扑折叠

<!-- 大纲 互连拓扑与折叠平面布线 -->

![](fig/topology_folded.svg){width=64%}

众核芯片以分段短导线数据包网络替代面积按 $O(N^2)$ 膨胀的全局交叉开关。折叠环面借奇偶交错排布把最长回环导线跨距严格封顶于 $2L$。

## 典型互连拓扑对分容量与跨距核算

::: {.并排 left=55%}
```python
        if kind == "mesh2d":
            deg, diam, bi_links, max_span = 4, 2 * (k - 1), k, 1
        elif kind == "torus2d":
            deg, diam, bi_links, max_span = 4, 2 * (k // 2), 2 * k, k - 1
        else:
            deg, diam, bi_links, max_span = 4, 2 * (k // 2), 2 * k, 2
```

| 64 核拓扑 | 直径 / 对分 | 上限 / 跨距 |
|---|---|---|
| 双向环网 | 32 / 4 | 0.125 / $1L$ |
| 二维网格 | 14 / 16 | 0.500 / $1L$ |
| 朴素环面 | 8 / 32 | 1.000 / $7L$ |
| 折叠环面 | 8 / 32 | 1.000 / $2L$ |
:::

均匀流量单核可持续注入上限满足 $\lambda_{\max} = \min(b, 2 B_B / N)$。在 64 核规模下折叠环面对分通道翻倍至 32 条，最长跨距压至 $2L$。

## 报文三级微片切分与虫孔信用流控

![](fig/switching_pipeline.svg){width=64%}

数据包切分为头、体、尾三级微片，配合上下游信用计数防止浅缓冲溢出。虫孔交换达成加性流水低延迟，满速无泡缓冲下限等于信用往返拍数。

## 虫孔通道依赖死锁与禁转弯破环路由

<!-- 大纲 虫孔交换与无死锁路由 -->

![](fig/cdg_turn_deadlock.svg){width=64%}

虫孔头微片受阻时体微片跨多跳原地占线，通道依赖图成环即诱发死锁。维序 XY 路由禁 4 种转弯，西向优先仅禁 2 种转弯即可破环并保留自适应。

## 零负载流水延迟与无环拓扑排序判定

::: {.并排 left=55%}
```python
    num_flits = (packet_bits + flit_bits - 1) // flit_bits
    saf_cycles = hops * (t_router + num_flits * t_link)
    pipelined_cycles = hops * (t_router + t_link) + (num_flits - 1) * t_link
    return {
        "num_flits": num_flits,
        "saf_cycles": saf_cycles,
        "vct_cycles": pipelined_cycles,
        "wormhole_cycles": pipelined_cycles,
```

```python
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

跨 6 跳传 16 微片包时，虫孔延迟由 108 拍降至 33 拍且无泡缓冲仅需 4 微片。入度归零拓扑排序验证 XY 与西向优先均严格无环。

## 共享物理链路的多虚拟通道去队头阻塞

![](fig/virtual_channel_hol.svg){width=64%}

单先进先出队列中受阻队头包会挡死后方去往空闲端口的包，把均匀吞吐压至约 58.6%。多虚拟通道复用物理线并发超车，并按虚拟网络隔离协议死锁。

## 虚通道路由器五级流水与前瞻投机压缩

<!-- 大纲 虚通道路由器与异构服务质量 -->

![](fig/router_pipeline.svg){width=64%}

经典虚通道路由器按路由计算、虚道分配、开关仲裁、开关穿越及链路穿越五级推进。借助前瞻路由与投机开关分配，单跳过站从 4 拍压缩至 2 拍。

## 多虚拟通道开关轮询仲裁与吞吐跃升

::: {.并排 left=55%}
```python
            vid = (rr_ptr + offset) % num_vcs
            if not vcs[vid]:
                continue
            dst, t_in = vcs[vid][0]
            if dst == "N" or (dst == "E" and east_ready):
                vcs[vid].popleft()
                if cycle < active_window:
                    active_done += 1
```

| 输入缓冲 | 活跃期吞吐 | 北向延迟 |
|---|---|---|
| 单 FIFO | 0.5000 | 23.5 拍 |
| 双虚通道 | 0.8333 | 1.0 拍 |
:::

东口拥塞而北口畅通时，双虚通道将活跃期吞吐提升 66.7%，北向延迟由 23.5 拍降至 1.0 拍。请求与响应分置独立虚拟网络可根除跨端点协议死锁。

## 负载攀升下的排队延迟与对分饱和渐近墙

![](fig/load_latency_wall.svg){width=64%}

轻载延迟贴近由拓扑平均跳数决定的零负载下限，重载逼近饱和拐点时排队延迟急剧陡升。多虚拟通道消除队头阻塞失速，折叠环面大幅拓宽平稳工作区。

## 无缓冲热土豆偏转与异构三级服务质量

![](fig/deflection_hetero_qos.svg){width=64%}

无缓冲路由器凭入出端口数相等砍掉输入队列，落败微片当拍偏转绕行并借黄金包消除活锁。异构芯片靠源端令牌桶、快车道虚通道与主存协同保障服务质量。

## 黄金包偏转选路与源端令牌桶限流调度

::: {.并排 left=55%}
```python
                    if 0 <= nx < grid_k and 0 <= ny < grid_k and name not in used_ports:
                        valid.append((name, nx, ny))
                        if abs(f["dst"][0] - nx) + abs(f["dst"][1] - ny) < cur_dist:
                            productive.append((name, nx, ny))
                chosen = productive[0] if productive else valid[0]
                if not productive:
                    deflections += 1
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

落败微片偏转绕行达成零缓冲零丢包，轮转黄金包保证直径跳数内必达。源端令牌桶配快车道虚通道将 CPU 最坏缺失排队从 43 拍压回 1 拍。
