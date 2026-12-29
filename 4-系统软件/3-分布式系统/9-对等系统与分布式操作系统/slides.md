# 对等系统与分布式操作系统

## 中心化出口瓶颈与对等网络自供血扩展
<!-- 大纲 弱连接流言与结构化路由 -->

![](fig/p2p_scale.svg){width=64%}

中心化分发受限于源站固定出口 $C_s$，百万节点并发拉取时单机吞吐摊薄为 $C_s / N$。对等网络令下载者同步上传已有分块，使全网总供给容量按 $C_s + N u$ 随规模线性自扩展。

## 流言反熵平方坍缩与 Bayou 双区日志合并

![](fig/gossip_bayou.svg){width=64%}

单纯推送在尾期呈 $s_t / e$ 线性拖尾，双向推拉则以 $s_{t+1} = s_t^2$ 平方坍缩将 256 节点收敛均值压至 7.55 轮。Bayou 区分已提交前缀与暂定后缀，靠回滚重放与依赖检查合并消解离线冲突。

## 非结构化泛洪风暴与 Chord 指状表寻址

![](fig/flooding_vs_chord.svg){width=64%}

非结构化覆盖网靠限跳泛洪寻路，易激起 $O(N)$ 报文风暴并遗留远端冷门盲区。结构化 Chord 环维护 $m$ 项倍增跨度指状表，每跳至少折半剩余环距，期望 $\frac{1}{2} \log_2 N$ 跳达标。

## Chord 后台环稳定化与无锁拓扑修复

::: {.并排 left=55%}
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

Chord 将决定寻址正确性的单步后继链与负责路由加速的指状表彻底解耦，新节点定位自身后继即可挂载入环。后台周期运行 `stabilize()` 核验前驱并发出反向通告闭合双向环链，64 节点动态入网稳定后平均仅需 2.86 跳。
:::

## Kademlia 异或前缀分桶与并发渐近查询

![](fig/kademlia_xor.svg){width=64%}

对称异或距离 $d(x, y) = x \oplus y$ 允许节点从任意入站业务报文中零开销顺带学习路由。桶满优先保留队首长寿老节点以抗扰动与女巫冲刷，配合 $\alpha = 3$ 并发迭代查询规避死节点超时。

## 内容寻址自校验与 BitTorrent 激励博弈
<!-- 大纲 对等分发激励与内网穿透 -->

![](fig/bittorrent_game.svg){width=64%}

内容寻址默克尔有向图以密码学哈希作为唯一内容标识，支撑不可信多源拉块自校验与跨版本去重。BitTorrent 稳态采用最稀缺优先选块防末块饿死，并以一报还一报畅通机制遏制搭便车。

## 一报还一报互惠畅通与乐观探路实现

::: {.并排 left=55%}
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

节点每 10 秒按相连同伴向本机贡献的实测速率重排上传通道，将前 4 个常规畅通槽奖励积极供血伙伴并阻塞零上传节点。每 30 秒额外轮换 1 个乐观畅通槽，用于发掘更快链路并扶持空手新手获取首块。
:::

## 内网网关映射形态与 STUN / ICE 打洞穿透

![](fig/nat_traversal.svg){width=64%}

圆锥型网关下的内网节点经 STUN 探明公网映射端点并借 ICE 互换后，并发互发探测包在网关状态表凿出放行针孔建立直连。遭遇端口随目标随机变迁的对称型网关时，系统自动回退至 TURN 中继保底转发。

## 页级共享内存孪生页与字节差异惰性合并
<!-- 大纲 跨机透明碰壁与集群内核 -->

::: {.并排 left=55%}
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

单写者页级共享内存将追踪粒度放大至 4 KiB 虚拟页，导致同页无交集并发写入引发跨网整页乒乓颠簸。惰性释放一致性配合首写拷贝孪生页与同步点提取字节差异，实现循环内零通信与按因果序无损合并。
:::

## 从单系统映像进程迁移到集群资源内核

![](fig/ssi_cluster_evolution.svg){width=64%}

早期单系统映像透明进程迁移受困于回调主节点的残余依赖，且无法抹平万倍网络延迟悬崖与局部死机。现代底座遂保留单机 Linux 内核充当故障舱壁配容器隔离，交由 Borg、Kubernetes 与 Ray 统一编排集群资源。

## Plan 9 进程私有命名空间克隆与联合挂载

::: {.并排 left=55%}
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
```

Plan 9 以统一 9P 文件协议将磁盘、合成进程目录 `/proc` 与网络栈 `/net` 导出为标准文件树，借 `rfork(RFNAMEG)` 赋予进程独立可拼装的私有命名空间。这一正交隔离模型直接孕育了 Linux 容器底座，并自然衔接下一节无中心拜占庭共识。
:::
