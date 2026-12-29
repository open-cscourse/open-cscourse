# 逻辑综合与物理设计

## 可综合硬件子集与三阶段综合映射

<!-- 大纲 逻辑综合与微结构优化 -->

![](fig/synthesis_aig_mapping.svg){width=64%}

硅片仅能落地边沿触发与定界空间展开的可综合 RTL 子集。综合器读取 RTL、SDC 约束与 `.lib` 库，依次完成通用网表翻译、与非倒相图化简与复合门映射。

## 加法器帕累托前沿与跨级寄存器重定时

![](fig/datapath_retiming.svg){width=64%}

加法器随周期收紧从行波进位自动切换至并行前缀树，沿面积延迟帕累托前沿折中。寄存器重定时将触发器跨组合子块前移以均衡流水级，零额外拍数缩短关键周期。

## 动态规划求解流水线寄存器重定时

::: {.并排 left=55%}
```python
            for i in range(k - 1, j):
                if (k - 1, i) not in dp:
                    continue
                cand_max = max(dp[(k - 1, i)][0], sum(blocks_ps[i:j]))
                cand_cuts = dp[(k - 1, i)][1] + ((j,) if k < num_stages else ())
                if best is None or cand_max < best[0]:
                    best = (cand_max, cand_cuts)
            dp[(k, j)] = best
```

| 切分配置 | 三级延迟 (ps) | 最小周期 | 主频 |
|---|---|---|---|
| `[3, 5]` | 450 / 170 / 220 | 550.0 ps | 1.82 GHz |
| `[2, 4]` | 300 / 240 / 300 | 400.0 ps | 2.50 GHz |
:::

函数 `retime_pipeline_stages` 在固定流水级数下用动态规划搜索最优触发器切分点。切分由 `[3, 5]` 前移至 `[2, 4]` 后，最慢级降至 300.0 ps，主频提升 37.5%。

## 布图规划硬宏保护圈与正交供电网

<!-- 大纲 布图供电与两步布局 -->

![](fig/floorplan_pdn.svg){width=64%}

大型 SRAM 硬宏须贴靠核心区边缘、引脚朝内并设禁布保护圈以留出中央走线通途。顶层超厚金属铺设正交供电条带经通孔柱直联底层 M1 电源轨，抑制瞬态压降与电迁移。

## 全局解析布局密度摊开与合法化交换

![](fig/placement_hpwl.svg){width=64%}

全局解析布局联合极小化光滑半周长线长与静电密度势能，将百万标准单元均匀推展至全核心区。随后合法化对齐行站点消除重叠，再经详细布局成对交换聚拢强耦合簇。

## 超图半周长线长与成对站点交换优化

::: {.并排 left=55%}
```python
        for i in range(len(cells)):
            for j in range(i + 1, len(cells)):
                c1, c2 = cells[i], cells[j]
                cur[c1], cur[c2] = cur[c2], cur[c1]
                cand_hpwl = compute_total_hpwl(cur, nets)
                if cand_hpwl < cur_hpwl - 1e-9:
                    cur_hpwl, swaps, improved = cand_hpwl, swaps + 1, True
                else:
                    cur[c1], cur[c2] = cur[c2], cur[c1]
```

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
:::

超边外接矩形半周长之和在二引脚与三引脚网线上精确等于曼哈顿最小树线长。6 颗合法化单元经 3 次站点交换后，总半周长线长由 27.2 um 降至 17.6 um。

## 对称 H 树时钟树综合与片上工艺变异

<!-- 大纲 时钟布线与时序签核 -->

![](fig/cts_skew_ocv.svg){width=64%}

时钟树综合构建几何对称 H 树与多级平衡缓冲器，严控全片触发器间的时钟偏斜。受控正偏斜可为长路径借出周期预算，签核时须叠加片上工艺变异早晚降额系数。

## 全局网格拥塞疏导与多层正交详细布线

![](fig/routing_layers.svg){width=64%}

全局布线在粗网格单元上统计需求与轨道容量，借拆线重布引导非关键网线绕开拥塞热点。详细布线在奇偶正交金属层间精确打孔清零 DRC，并借跳层消解刻蚀天线效应。

## 有向无环图正反向传播与 WNS / TNS

::: {.并排 left=55%}
```python
    for u in topo:
        arrival[u] = (t_cq_ps if not pred[u] else max(arrival[p] for p in pred[u])) + nodes[u]
    for u in reversed(topo):
        required[u] = (clk_period_ps - t_setup_ps) if not succ[u] else min(
            required[s] - nodes[s] for s in succ[u])
    slack = {u: round(required[u] - arrival[u], 2) for u in nodes}
    ep_slacks = {u: slack[u] for u in topo if not succ[u]}
    wns = min([0.0] + list(ep_slacks.values()))
    tns = sum(s for s in ep_slacks.values() if s < 0.0)
```

| 采样端点 | 到达 | 要求 | 裕量 |
|---|---|---|---|
| `OUT1` | 530 ps | 460 ps | -70.0 ps |
| `OUT2` | 490 ps | 460 ps | -30.0 ps |
| `OUT3` | 230 ps | 460 ps | +230.0 ps |
:::

静态时序分析免输入测试激励，经一次正反向拓扑扫描即可在线性时间内穷举全图路径裕量。500.0 ps 周期下 WNS 为 -70.0 ps 标定瓶颈，TNS 为 -100.0 ps 刻画违例广度。

## 保持违例缓冲器收敛与全开源后端工具链

![](fig/sta_closure_openeda.svg){width=64%}

时序收敛严守先修建立违例、后修保持违例的次序，因保持不等式不含周期，流片后降频无法补救。开源栈由 Yosys 联动 OpenROAD 与 130 nm 开源 PDK 直通 GDSII 版图。

## 含正时钟偏斜的双端缓冲器时序收敛

::: {.并排 left=55%}
```python
    for p in paths:
        skew = p["skew_ps"]
        setup_pre = (clk_period_ps + skew) - (p["t_cq"] + p["t_comb_max"] + p["t_setup"])
        hold_pre = (p["t_cq"] + p["t_comb_min"]) - (p["t_hold"] + skew)
        n_buf = 0 if hold_pre >= 0.0 else math.ceil((-hold_pre) / buf_min_ps)
        setup_post, hold_post = setup_pre - n_buf * buf_max_ps, hold_pre + n_buf * buf_min_ps
```

| 路径 | 偏斜 | 缓冲 | 建立 / 保持 (ps) |
|---|---|---|---|
| `P_crit` | +30 ps | 0 颗 | +10.0 / +185.0 |
| `P_short1` | +20 ps | 1 颗 | +322.0 / +17.0 |
| `P_short2` | +45 ps | 2 颗 | +344.0 / +6.0 |
:::

长路径 `P_crit` 借 +30.0 ps 有用正偏斜令建立裕量转正为 +10.0 ps。两条受正偏斜冲击的短路径分别插入 1 颗与 2 颗延迟缓冲器，双端时序裕量全部收敛转正。
