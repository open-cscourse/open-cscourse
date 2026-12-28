# 对等系统与分布式操作系统

## 本节逻辑脉络与核心问题

<!-- 大纲 弱连接复制与对等路由 -->

![](fig/roadmap.svg){width=72%}

跨出受控机房后，系统须靠局部流言收敛状态并以对数邻居定位广域资源；向内探索透明边界，则揭示了共享内存与分布式内核向现代容器编排的演进。

## 流行病推拉反熵与 Bayou 弱连接乐观复制

![](fig/gossip_bayou.svg){width=60%}

单纯推送在收尾期呈线性指数拖尾，拉取与双向推拉则以 $s_{t+1} = s_t^2$ 二次坍缩；Bayou 区分已提交前缀与暂定后缀，靠回滚重放与依赖检查合并消解离线冲突。

## 反熵二次收敛递推与 Bayou 双区日志重放

::: {.并排 left=48%}
```python
def anti_entropy_theory_trace(num_nodes, rounds, mode="push-pull"):
    """按均匀随机配对模型递推单源更新后各轮剩余未感染节点比例 s_t。"""
    s = 1.0 - 1.0 / num_nodes
    trace = [s]
    for _ in range(rounds):
        push_stay = (1.0 - 1.0 / num_nodes) ** (num_nodes * (1.0 - s))
        if mode == "push":
            s = s * push_stay
        elif mode == "pull":
            s = s * s
        elif mode == "push-pull":
            s = (s * s) * push_stay
        else:
            raise ValueError("未知反熵模式")
        trace.append(s)
    return trace
```

```python
    def rebuild_state(self):
        """回滚暂定视图，先按提交序号重放已提交日志，再按逻辑时间戳序重放暂定日志。"""
        self.calendar.clear()
        self.committed_log.sort(key=lambda e: e[0])
        self.tentative_log.sort(key=lambda e: (e[1][0], e[1][1]))
        for _, entry in self.committed_log:
            self._apply_entry(entry)
        if self.is_primary and self.tentative_log:
            for entry in self.tentative_log:
                csn = self.next_csn
                self.next_csn += 1
                self.committed_log.append((csn, entry))
                self._apply_entry(entry)
            self.tentative_log.clear()
        else:
            for entry in self.tentative_log:
                self._apply_entry(entry)
```
:::

双向推拉在 `256` 节点上将全覆盖轮数均值压至 `7.55` 轮；双区日志确定性重放保证相同日志集必收敛至同一日程视图。

## Chord 指状表倍增路由与 Kademlia 异或桶

![](fig/chord_kademlia.svg){width=60%}

Chord 用 $m$ 项倍增指状表每次折半环距，以 $O(\log N)$ 邻居达成对数跳数定位；Kademlia 借对称异或距离顺带学习路由，并以长寿优先 $k$ 桶抵御节点扰动。

## Chord 指状表转发与后台环稳定化实现

::: {.并排 left=52%}
```python
    def find_successor(self, key, directory):
        """沿指状表倍增缩距转发查询，定位键 key 的顺时针后继节点并统计路由转发跳数。"""
        curr = self
        hops = 0
        limit = len(directory) + 2
        while not in_half_open_right(key, curr.node_id, curr.successor):
            nxt = curr.closest_preceding_node(key, directory)
            if nxt.node_id == curr.node_id or hops > limit:
                break
            curr = nxt
            hops += 1
        return curr.successor, hops
```

```python
    def stabilize(self, directory):
        """后台周期核验后继的前驱指针，发现新插入节点时修正后继并发出反向通知。"""
        succ = directory[self.successor]
        x = succ.predecessor
        if x is not None and x in directory and in_strict_open(
            x, self.node_id, self.successor
        ):
            self.successor = x
            succ = directory[self.successor]
        self.finger[0] = self.successor
        succ.notify(self.node_id)
```
:::

将保障正确性的单步后继链与加速指状表解耦，后台周期核验前驱并反向通知，即可在并发入网扰动下无锁闭合环拓扑。

## 内容寻址有向图、BitTorrent 激励与分层 CDN

<!-- 大纲 对等内容分发与博弈激励 -->

![](fig/cas_bittorrent.svg){width=60%}

内容寻址 Merkle 图实现不可信多源拉取自校验与去重；BitTorrent 用稀缺优先与互惠畅通自扩展机群带宽，商业低延迟流量则由分层 CDN 回源护盾承载。

## 稀缺优先选块与一报还一报畅通状态机

::: {.并排 left=48%}
```python
def select_rarest_piece(local_have, peer_bitfields):
    """在本地缺失且邻居持有的分片集合中挑选全群副本数最少的稀缺分片。"""
    counts = {}
    for bf in peer_bitfields:
        for p in bf:
            if p not in local_have:
                counts[p] = counts.get(p, 0) + 1
    if not counts:
        return None
    return min(counts.items(), key=lambda item: (item[1], item[0]))[0]
```

```python
def tit_for_tat_unchoke(upload_rates_from_peers, regular_slots=4, optimistic_peer=None):
    """按对端向本机贡献的下载速率降序畅通前 k 名互惠节点，并附带 1 个乐观畅通槽位。"""
    ranked = sorted(
        [(peer, rate) for peer, rate in upload_rates_from_peers.items() if rate > 0],
        key=lambda x: (-x[1], x[0]),
    )
    unchoked = [peer for peer, _ in ranked[:regular_slots]]
    if optimistic_peer is not None and optimistic_peer not in unchoked:
        unchoked.append(optimistic_peer)
    return unchoked
```
:::

稀缺优先最大化分片存活多样性以防末块饿死；前 `4` 名常规互惠槽惩罚零上传搭便车者，乐观畅通槽则发掘高速伙伴并扶持新手起步。

## 页级共享内存伪共享、Plan 9 与容器编排演进

<!-- 大纲 分布式共享内存与分布式内核 -->

![](fig/dsm_ssi_plan9.svg){width=60%}

TreadMarks 借惰性释放一致性与孪生页差异合并消除 `4 KiB` 页级伪共享颠簸；Plan 9 用统一 `9P` 协议与进程私有命名空间孕育了现代容器隔离底座。

## 孪生页差异合并与 Plan 9 私有命名空间绑定

::: {.并排 left=50%}
```python
    def _flush_local_diff(self):
        """对比当前脏页与孪生页生成紧凑差异字典，销毁孪生页并推进本节点向量区间。"""
        if self.twin is None:
            return None
        diff = {
            i: cur for i, (old, cur) in enumerate(zip(self.twin, self.page)) if old != cur
        }
        self.twin = None
        if not diff:
            return None
        self.vc[self.node_id] += 1
        record = (self.node_id, tuple(self.vc), diff)
        self.diff_store.append(record)
        return record
```

```python
    def bind(self, mount_point, provider_dict, mode="REPLACE"):
        """将本地或远端 9P 服务导出的合成文件树绑定到当前进程命名空间挂载点。"""
        cur = self.mounts.get(mount_point, [])
        if mode == "REPLACE" or not cur:
            self.mounts[mount_point] = [provider_dict]
        elif mode == "BEFORE":
            self.mounts[mount_point] = [provider_dict] + cur
        elif mode == "AFTER":
            self.mounts[mount_point] = cur + [provider_dict]
        else:
            raise ValueError("不支持的绑定模式")

    def rfork_nameg(self):
        """模拟 rfork(RFNAMEG) 写时复制克隆父进程命名空间，后续绑定互不干扰。"""
        return Plan9Namespace(self.mounts)
```
:::

同页并发写者对比孪生页提取字节级差异按因果序合并；进程写时克隆命名空间后按需嫁接远端 `9P` 资源，衔接第 4.3.10 节无中心拜占庭共识。
