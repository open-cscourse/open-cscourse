# 网站架构与云计算

在第 4.1.13 节中，我们从单机视角剖析了硬件辅助虚拟机与内核命名空间容器的隔离机理；在第 4.2.3 节至第 4.2.5 节中，我们贯通了异步事件驱动服务器、超文本传输协议（Hypertext Transfer Protocol，简称 HTTP）以及克洛斯（Clos）脊叶数据中心网络；在第 4.3.1 节至第 4.3.7 节中，我们又掌握了远程过程调用（Remote Procedure Call，简称 RPC）、Raft 共识协调、分布式存储与批流计算。当这些子系统共同支撑亿级用户在线网站与公共云计算平台时，架构师需要化解三组全栈挑战。第一是高扇出微服务下的响应尾延迟挑战，单次前端请求往往并发触发数十至上百次内部 RPC，个别后端节点的瞬态停顿会被指数级放大；第二是高读写比下的大规模缓存一致性与防崩挑战，内存缓存既要阻断并发读写交错留下的陈旧脏值，又要抵御热点失效惊群、空键穿透与分片过载雪崩；第三是万台级机房的资源利用率与多租户弹性挑战，云底座须在硬件级安全隔离的前提下，依托声明式容器编排、在线离线混部与事件驱动无服务器计算摊薄刚性硬件折旧与电力开销。本小节将围绕这三组挑战展开系统剖析。

本小节预先确立三点讨论约定。第一，运行网关、业务逻辑、缓存或编排代理的物理与虚拟计算节点统称为“CPU 主机”，响应延迟采用分位数口径（如 `p95` 与 `p99` 分别表示 `95%` 与 `99%` 的请求耗时不超过该阈值）；第二，内存与存储统一采用二进制精确单位（如 `5 MiB`、`64 GiB`），虚拟化页表、数据中心网络、Raft 共识与一致性哈希分别衔接第 4.1.13 节、第 4.2.5 节、第 4.3.4 节与第 4.3.6 节；第三，配套仓库 `code/web_cloud.py` 用纯 Python 标准库提供了扇出对冲请求、租约旁路缓存、有界负载一致性哈希、声明式调谐混部及无服务器快照保活池的教学示意实现，所有结论均可经 `code/test.py` 直接运行核验。全节按五步脉络层层下沉展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。承接第 4.1.13 节虚拟化与容器、第 4.2.4 至 4.2.5 节数据中心网络以及第 4.3.1 至 4.3.7 节分布式存储与计算，依次剖析多层无状态横向扩展网站架构与扇出尾延迟治理、大规模分布式缓存一致性与防崩保护、仓库级计算机能效结构与微虚拟机云底座、声明式容器编排与在线离线混部，以及事件驱动缩容至零的无服务器计算。](fig/roadmap.svg){width=94%}

第一部分将分析在线网站从单机纵向扩容走向五层无状态横向扩展的分工架构，追踪请求穿过域名解析、四层与七层负载均衡网关、无状态微服务层与分片存储底座的通路，推导并行扇出尾延迟放大公式并阐述对冲请求与绑定请求削平长尾的机制。

第二部分将对比旁路缓存、直写写回缓存与社交图分布式缓存的拓扑，揭示并发读未命中与数据库更新交错产生脏缓存的根源，解析 `64` 位租约令牌消除旧值回填与热点惊群的原理，并给出防范缓存击穿、穿透与雪崩的方案及有界负载一致性哈希算法。

第三部分将下沉至物理机房，阐述仓库级计算机（Warehouse-Scale Computer，简称 WSC）的资源池化解耦、电能使用效率指标与总拥有成本构成，厘清三层云服务抽象，并对比传统软件设备模拟、专用硬件卸载与微虚拟机在多租户强隔离下的开销演进。

第四部分将比较单体式、双层邀约式与共享状态乐观并发式三类集群调度器，详解 Kubernetes 水平触发声明式调谐循环及容器组、网络与存储插件模型，推导基于请求配额与服务质量等级的在线离线混部及分级内存驱逐策略。

第五部分将拆解无服务器计算在缩容至零后面临的四阶段冷启动延迟，阐明微虚拟机内存快照按需恢复、预热进程池与保活窗口如何兼顾低尾延迟与低驻留成本，并探讨无状态短命算力同托管状态底座解耦后的工程边界。

读完本小节，读者应当能够说明五层无状态网站架构的分工，推导扇出尾延迟放大概率并解释对冲请求原理；能够区分旁路与直写缓存，阐述租约令牌防脏写防惊群的过程以及击穿、穿透、雪崩与有界一致性哈希的对策；能够核算仓库级计算机的电能使用效率，区分三层云服务并说明硬件卸载虚拟化与微虚拟机的优势；能够对比三类集群调度器，阐释水平触发调谐循环与在线离线混部分级驱逐机制；能够拆解无服务器冷启动开销，说明微虚拟机快照恢复与算力状态解耦的权衡（正文末尾附有简明参考解答，供学完对照自检）。

## 网站横向扩展架构

早期单体网站依靠升级单台高端多路服务器的核数与内存实施纵向扩展（Scale-Up），但很快受制于单机内存总线带宽、输入输出上限与单点故障风险。现代大型网站普遍转向横向扩展（Scale-Out），用成百上千台标准商用 CPU 主机共同承载流量。横向扩展的首要准则是将业务计算层改造为无状态（Stateless）实例，把会话令牌、购物车及业务状态全部外置到后端缓存与分片存储中，令任意应用节点等价可替。围绕这一准则，大型在线网站形成了五层横向扩展体系，与扇出尾延迟对冲机制一同展示在下图中。

![多层无状态横向扩展网站架构与并行扇出尾延迟对冲请求机制图。左栏自顶向下展示地理就近 DNS 与任播四层负载均衡、执行 TLS 卸载和限流熔断的七层 API 网关、会话外置的无状态微服务集群，以及由分布式内存缓存与分片持久化数据库组成的状态底座；右栏给出并行等待 m 个子服务时的尾延迟概率放大公式，并展示在单节点 p95 阈值处向独立副本发射对冲请求以截断长尾延迟的时序。](fig/scaleout_tail.svg){width=94%}

如上图左栏所示，外部请求依次穿过五层组件。第一层是权威域名系统（Domain Name System，简称 DNS）与边界网关协议任播（Anycast）接入，地理感知 DNS（GeoDNS）将用户导向最近健康机房。第二层是传输层四层负载均衡（L4 Load Balancer，如 Google Maglev 与 Linux IPVS），交换机借等价多路径（Equal-Cost Multi-Path，简称 ECMP）将传输控制协议（TCP）报文散列至软件四层转发池，再按五元组一致性哈希与本地连接表分发给后端，使节点扩缩容时不断开既有连接，下行大流量场景还可启用直接服务器返回（Direct Server Return，简称 DSR）旁路回程转发。第三层是七层反向代理与应用程序编程接口网关（L7 Reverse Proxy and API Gateway，如 Nginx 与 Envoy），统一终结传输层安全协议（TLS）握手，解析 HTTP 路径并执行鉴权、协议转换、令牌桶限流与异常熔断。第四层是无状态微服务集群，按实时负载秒级增减副本。第五层是有状态底座，依靠分布式内存缓存拦截高频读取，后方借第 4.3.6 节只读副本与分片数据库承载持久状态。

微服务细粒度拆分带来了敏捷扩容，却在聚合链路上引发了显著的扇出尾延迟放大。门户首页或搜索接口收到一次请求后，常需经第 4.3.1 节异步 RPC 向 $m$ 台独立叶节点并行发出子请求，并等待最慢子请求返回后拼装结果。Jeffrey Dean 与 Luiz André Barroso 系统揭示了这一长尾放大规律[^tail-scale]。

[^tail-scale]: 并行扇出尾延迟概率放大模型、对冲请求与跨队列绑定取消机制由 Jeffrey Dean 与 Luiz André Barroso 在《The Tail at Scale》（Communications of the ACM，第 56 卷第 2 期，2013 年，第 74 至 80 页）中确立。

设单个叶节点因垃圾回收停顿、多核排队或微突发拥塞而超出单机 `p99` 阈值 $T_{99}$ 的概率为 $p = 0.01$。当聚合器并行等待 $m$ 个统计独立子请求全部完成时，所有子请求均不超过 $T_{99}$ 的概率为 $(1 - p)^m$，整笔顶层请求受最慢叶节点拖累而超出 $T_{99}$ 的概率为

$$P\left(\max_{1 \le i \le m} L_i > T_p\right) = 1 - (1 - p)^m$$

当 $p = 0.01$ 时，$m = 50$ 路并行扇出撞上单机长尾的概率升至 $1 - 0.99^{50} \approx 39.50\%$；$m = 100$ 路扇出时高达 $1 - 0.99^{100} \approx 63.40\%$，单机百里挑一的偶发停顿演变为逾六成用户遭遇的常态卡顿！即便单机达到 `p99.9`（$p = 0.001$），百路扇出下仍有 `9.52%` 的顶层请求落入长尾。

由于多数长尾源于单副本局部瞬态抖动，工程上采用对冲请求（Hedged Requests，见前图右栏）加以抑制。调用方发出主请求后，一旦耗时跨过单服务 `p95` 阈值仍未返回，立即向第二台独立副本补发幂等对冲次请求，采纳先到结果并取消慢请求。进阶的绑定请求（Tied Requests）则同时入队两台副本并附带伙伴地址，先被工作线程取出的副本立即跨网通知伙伴退队，进一步压低重复执行开销。

此处选取 `50` 路并行扇出聚合查询（`2000` 次独立试验，单机延迟含 `95%` 常态 `8` 至 `12 ms`、`4%` 排队 `25` 至 `40 ms`、`1%` 停顿 `120` 至 `180 ms`）作为示例。之所以选择该重尾分布并在略高于单机 `p95`（`12 ms`）的 `15.0 ms` 处设置对冲阈值，是因为它贴合线上微服务真实分位数跨度，能定量展示用极小额外流量换取长尾骤降的效果。以下示意代码取自 `code/web_cloud.py`。

```python
def fanout_tail_prob(single_tail_p, fanout_m):
    """计算 m 个独立并行子请求中至少一个撞上单节点长尾（概率 p）的端到端概率。"""
    return 1.0 - ((1.0 - single_tail_p) ** fanout_m)
```

```python
def simulate_fanout_hedged(trials=2000, fanout_m=50, hedge_delay_ms=None, seed=42):
    """仿真并行扇出请求的端到端延迟分位数及对冲请求带来的额外调用比例。"""
    rng = random.Random(seed)
    root_latencies = []
    total_calls = 0
    base_calls = trials * fanout_m
    for _ in range(trials):
        max_leaf = 0.0
        for _ in range(fanout_m):
            first = _sample_leaf_latency(rng)
            total_calls += 1
            if hedge_delay_ms is not None and first > hedge_delay_ms:
                second = _sample_leaf_latency(rng)
                total_calls += 1
                leaf = min(first, hedge_delay_ms + second)
            else:
                leaf = first
            if leaf > max_leaf:
                max_leaf = leaf
        root_latencies.append(max_leaf)
    root_latencies.sort()
    extra_ratio = (total_calls - base_calls) / base_calls
    return {
        "p50": percentile(root_latencies, 50),
        "p95": percentile(root_latencies, 95),
        "p99": percentile(root_latencies, 99),
        "extra_ratio": extra_ratio,
    }
```

经 `code/test.py` 核验，无对冲时 `50` 路聚合的 `p99` 达 `178.9 ms`；在 `15.0 ms` 触发对冲后，额外后端调用仅增加 `5.10%`，两副本同时撞上 `1%` 停顿的概率降至万分之一，聚合 `p99` 降至 `51.6 ms`。生产落地须保证接口幂等并在网关限制全局重试预算上限，防止后端整体过载时引发重试风暴。

## 大规模缓存系统

在线社交与电商负载的读写比常达百比一以上。单机磁盘库吞吐仅数万次每秒，而内存键值缓存（如多线程 Memcached 与支持丰富数据结构的 Redis）能在百微秒延迟下提供近百万次每秒点查。按缓存与数据库的协作拓扑，常见架构分为三类。第一类是旁路缓存（Look-Aside / Demand-Fill Cache），应用先查缓存，未命中时自行查库并回填；第二类是直写与写回缓存（Write-Through / Write-Back Cache），应用只读写缓存代理，由代理同步写穿或异步批量刷入数据库；第三类是面向社交图谱的读穿直写分布式图缓存 Facebook TAO[^memcache-tao]，它将顶点与关联边缓存在两级代理池中，写操作直达主库并沿复制流广播定点失效或刷新，保障同连接“读己之写”语义。

[^memcache-tao]: 大规模旁路 Memcached 租约机制由 Rajesh Nishtala 等在《Scaling Memcache at Facebook》（USENIX NSDI，2013 年）中提出；社交图直写分布式缓存参见 Nathan Bronson 等《TAO, Facebook's Distributed Data Store for the Social Graph》（USENIX ATC，2013 年）。

在通用旁路缓存中，若写线程更新数据库后直接调用缓存 `SET` 覆写新值，两笔并发更新极易因网络乱序造成“后写数据库者先写缓存、先写数据库者后把旧值盖回缓存”的长期脏数据。因此旁路模式普遍采取“先更新数据库，再调用 `DELETE` 使缓存键失效（Cache Invalidation）”的策略。即便如此，高并发下仍存在两重隐患，其机理与防护如下图所示。

![旁路缓存 64 位租约令牌防脏写防惊群与有界负载一致性哈希防雪崩机制图。左栏上方展示读者持租约回源期间若遇写者更新数据库并调用失效操作，租约即被同步作废，阻断迟到读者把旧值重新塞回缓存；左栏下方对比冷却期单飞与负缓存防穿透同 TAO 直写图缓存；右栏展示有界负载一致性哈希为每台缓存分片设定 (1+epsilon) 瞬时容量上限，使突发超热键流量沿环顺时针溢出至健康邻节点并配合生存期随机抖动消除雪崩。](fig/cache_leases.svg){width=94%}

第一重隐患是并发旧值回填竞态。读者 `R1` 未命中后从数据库读出旧值 `v1` 并因调度挂起；期间写者 `W1` 将数据库改为 `v2` 并调用缓存 `invalidate`；随后 `R1` 醒来将过期 `v1` 写入缓存，直至生存期（Time-To-Live，简称 TTL）结束前持续污染读请求。第二重隐患是热点失效惊群（Thundering Herd，亦称缓存击穿 Cache Stampede），秒杀或热点动态键过期的瞬间，数千并发读同时未命中并涌向数据库执行重复重查询，迅速耗尽连接池。

Rajesh Nishtala 等提出租约（Lease）机制统一化解这两重隐患。读者查询未命中键 `k` 时，缓存节点颁发一枚绑定在 `k` 上的 `64` 位单调租约令牌；任何 `invalidate(k)` 删除缓存的同时会一并清除该键的在途租约，使迟到读者持作废令牌调用 `set_with_lease` 时因失配被拒（`STALE_REJECTED`）。同时，缓存节点对同一键设立租约颁发冷却窗口（如数秒内仅发一枚令牌），后续并发未命中读者均收到短暂等待重试（`WAIT_RETRY`）指示，待持牌先锋填妥缓存后即可全员内存命中。

此外，生产缓存还须防范缓存穿透（Cache Penetration）与缓存雪崩（Cache Avalanche）。缓存穿透指高频查询数据库中根本不存在的主键，导致每次请求穿透缓存直击磁盘库；防护手段一是查库确认不存在时仍持租约写入短生存期空值哨兵（`NULL_SENTINEL`）负缓存，二是在前置层部署紧凑位图布隆过滤器（Bloom Filter）直接拦截非法键。缓存雪崩则源于大批量键同一时刻集体过期，或单个缓存分片被突发超热键压垮引发级联故障。除在基准 TTL 上叠加随机时间抖动（TTL Jitter）打散过期时刻外，针对单热点键导致的分片倾斜，Vahab Mirrokni 等提出了有界负载一致性哈希（Consistent Hashing with Bounded Loads）[^bounded-ch]。

[^bounded-ch]: 有界负载一致性哈希算法与热点溢出理论界由 Vahab Mirrokni、Mikkel Thorup 与 Morteza Zadimoghaddam 在《Consistent Hashing with Bounded Loads》（ACM-SIAM SODA，2018 年）中证明。

设总并发请求数为 $L$、缓存分片数为 $N$、均衡松弛因子为 $c = 1 + \epsilon$（如 $c = 1.25$），每台节点的瞬时容量上界设为 $\lceil c \cdot L / N \rceil$。路由时沿虚拟节点哈希环顺时针探测，原主分片未满时保持固定映射，一旦原主分片触顶，溢出流量即顺时针分流至首台未满后继分片（见前图右栏），把最热节点负载严格封顶在均值的 $1 + \epsilon$ 倍内。

此处选取租约缓存并发竞态、百并发热点失效、不存在键查询以及 `4` 分片承受 `400` 次倾斜请求（单一超热键占 `240` 次）作为示例。之所以选择该组合场景，是因为它能用自包含逻辑完整复现脏写拦截、单飞查库、防穿透与 $c = 1.25$ 热点削峰。以下核心代码取自 `code/web_cloud.py`。

```python
class LeaseLookAsideCache:
    """带单调租约令牌、冷却窗口与空值负缓存的分布式旁路缓存节点。"""

    def __init__(self, holdoff_sec=5.0):
        self.store = {}          # key -> (value, expire_ts)
        self.leases = {}         # key -> (token_id, grant_ts)
        self.next_token = 1
        self.holdoff_sec = holdoff_sec

    def get_or_lease(self, key, now):
        """读命中直接返回；未命中时在冷却期内仅向首个读者颁发回填租约令牌。"""
        entry = self.store.get(key)
        if entry is not None and entry[1] > now:
            return ("HIT", entry[0])
        active = self.leases.get(key)
        if active is not None and (now - active[1]) < self.holdoff_sec:
            return ("WAIT_RETRY", None)
        token = self.next_token
        self.next_token += 1
        self.leases[key] = (token, now)
        return ("MISS_GRANTED", token)

    def set_with_lease(self, key, value, token, now, ttl_sec=60.0):
        """仅当租约令牌仍有效且匹配时才允许写回缓存，拦截陈旧读回填与穿透。"""
        active = self.leases.get(key)
        if active is None or active[0] != token:
            return "STALE_REJECTED"
        del self.leases[key]
        val = NULL_SENTINEL if value is None else value
        self.store[key] = (val, now + ttl_sec)
        return "STORED"

    def invalidate(self, key):
        """数据库更新后删除缓存键并同步作废在途租约，封堵并发旧值回填。"""
        self.store.pop(key, None)
        self.leases.pop(key, None)
```

在 `code/test.py` 核验中，`invalidate` 后迟到读者的回填被判为 `STALE_REJECTED`；`100` 并发未命中仅颁发 `1` 张租约查库，其余 `99` 个请求等待后全部命中；空键命中 `NULL_SENTINEL`；有界负载一致性哈希将最热分片请求数从无界时的 `278` 次严格限制在上限 `125` 次。

## 仓库级计算机与云计算

承载海量互联网服务的现代数据中心本身已演进为由数万台同构服务器经高速网络互连而成的单一巨型机器，Luiz André Barroso 与 Urs Hölzle 等将其定义为仓库级计算机（WSC）[^wsc-book]。仓库级计算机依托第 4.2.5 节百吉比特级无阻塞脊叶胖树网络实现资源池化与硬件解耦（Resource Disaggregation），使计算核、内存池与第 4.3.6 节远端分布式块及对象存储按独立周期弹性配比。在数十兆瓦级机房中，基础设施能效以电能使用效率（Power Usage Effectiveness，简称 PUE）度量

$$\text{PUE} = \frac{P_{\text{机房总输入功率}}}{P_{\text{IT 计算设备功率}}} \ge 1.0$$

分子与分母之差消耗在配电转换与空调冷却上。传统企业机房 PUE 常达 `1.6` 至 `2.0`，而超大规模云数据中心借高压直流配电、冷热风道隔离、自然新风与液冷将全年 PUE 压至 `1.10` 左右。即便如此，在机房总拥有成本（Total Cost of Ownership，简称 TCO，含基建服务器折旧摊销 CapEx 与持续电力运维支出 OpEx）中，硬件折旧与基础供电按日刚性支出；若平均利用率停留在专机专用的 `15%` 至 `20%`，单位算力成本将极为高昂。

[^wsc-book]: 仓库级计算机的硬件解耦、PUE 能效核算与 TCO 成本模型参见 Luiz André Barroso、Urs Hölzle 与 Parthasarathy Ranganathan《The Datacenter as a Computer, Designing Warehouse-Scale Machines》（第 3 版，Morgan & Claypool，2018 年）。

云计算通过多租户统计复用将仓库级计算机转化为按量计费的公用设施。按云平台接管深度，服务抽象自底向上分为三层，同多租户虚拟化隔离演进一并展示在下图中。

![仓库级计算机（WSC）能效结构、云服务分层抽象与多租户轻量微虚拟机演进图。左栏展示仓库级计算机依托脊叶网络解耦资源并追求趋近 1.10 的电能使用效率（PUE），自底向上提供 IaaS 基础设施、PaaS 托管平台与 SaaS 终端应用三层云服务；右栏对比传统 KVM 加 QEMU 全设备模拟、将网络存储与安全卸载至专用 DPU 硬件板卡的 AWS Nitro 架构，以及五万行 Rust 编写、单实例内存开销低于 5 MiB 且启动快于 125 毫秒的 Firecracker 微虚拟机。](fig/wsc_microvm.svg){width=94%}

如上图左栏所示，底层基础设施即服务（Infrastructure as a Service，简称 IaaS，如 Amazon EC2）交付弹性虚拟机、虚拟私有云（VPC）软件定义网络与远程云块盘；中间层平台即服务（Platform as a Service，简称 PaaS，如托管数据库 Aurora、托管缓存与消息流）由云端自动负责分片容灾与备份补丁；顶层软件即服务（Software as a Service，简称 SaaS）直接交付终端业务应用。

在多租户公有云同机混部不可信代码时，第 4.1.13 节剖析的普通命名空间容器虽启动仅约 `2 ms`，但共用单一宿主机内核，三百余个系统调用构成了较宽的逃逸攻击面；传统 `KVM + QEMU` 虚拟机虽借硬件扩展页表（EPT）与独立客户机内核筑起硬边界，却背负百万行主板与外设模拟代码，单实例额外占用数百兆字节内存且启动耗时数秒。现代云底座沿着两条软硬件路线突破了这一权衡（见上图右栏）。第一条是面向通用 IaaS 实例的专用硬件卸载路线，以 AWS Nitro 为代表，将 VPC 网络封装、远程 NVMe 云块盘模拟与安全监控全部卸载至独立 PCIe 数据处理器板卡（Data Processing Unit，简称 DPU，或智能网卡），结合单根输入输出虚拟化（SR-IOV）直通客户机，使宿主机监控器减薄至近零虚拟化退出，逼近裸金属性能。第二条是面向高密度短命负载的极简微虚拟机（MicroVM）路线，以 AWS Firecracker[^firecracker] 为代表，基于 KVM 硬隔离并用约五万行 Rust 代码剔除 BIOS 固件与 PCI 总线模拟，仅保留精简 `virtio-net` 与 `virtio-block` 设备，外加宿主机 `chroot` 与 `seccomp` 系统调用白名单禁锢，将单实例监控器内存压至 `5 MiB` 以下、客户机用户态启动时间压至 `125 ms` 以内。

[^firecracker]: 面向多租户高密度无服务器与容器负载的 Firecracker 微虚拟机架构与开销评测由 Alexandru Agache 等在《Firecracker, Lightweight Virtualization for Serverless Applications》（USENIX NSDI，2020 年）中发表。

## 集群管理与容器编排

要在数万台服务器池上自动放置作业、自愈硬件故障并提升整机利用率，云机房需要集群管理系统充当“数据中心操作系统”。大规模集群调度器（Cluster Scheduler）经历了三代架构演进[^borg-omega]。第一代是集中单体式调度器（如谷歌 Borg），单逻辑主控 BorgMaster 基于 Paxos 存储维护单元状态，借状态缓存、任务等价类与随机抽样执行“可行性过滤加多维打分”启发式放置，同时统管在线服务与离线批作业。第二代是双层资源邀约调度器（如 Apache Mesos），底层主控将空闲资源封装为悲观锁定的资源邀约（Resource Offers）轮流发给上层计算框架，但单框架持局部邀约时缺乏全局空闲视野，易在跨机约束下产生次优放置。第三代是共享状态乐观并发调度器（如谷歌 Omega 与云原生标准 Kubernetes），将全局状态托管于强一致版本化存储，允许多控制器无锁并行读取全局快照并经原子比较并交换（CAS）版本校验提交决策，兼顾全局视野与并发扩展性。

[^borg-omega]: 谷歌生产集群管理器 Borg 架构与在离线混部实证见 Abhishek Verma 等《Large-scale cluster management at Google with Borg》（ACM EuroSys，2015 年）；双层资源邀约见 Benjamin Hindman 等《Mesos》（USENIX NSDI，2011 年）；共享状态乐观并发调度见 Malte Schwarzkopf 等《Omega》（ACM EuroSys，2013 年）。

Kubernetes 控制面与单机在线离线超卖混部机制如下图所示。

![Kubernetes 声明式调谐控制循环与单机 QoS 在线离线超卖混部机制图。左栏上方展示 API Server 将期望状态持久化于 Raft 共识存储 etcd 中，控制器、调度器与节点 Kubelet 依托水平触发持续比对期望状态与实际观测状态并驱动 CNI 网络和 CSI 存储卷收敛；左栏下方展示 64 GiB 物理节点按 48 GiB 请求配额保障在线服务底线，同时由零配额 BestEffort 离线任务回收利用闲置内存，并在波峰超压时按 QoS 优先级精准驱逐离线任务；右栏对比无服务器计算冷启动优化与算力状态解耦。](fig/k8s_serverless.svg){width=94%}

如上图左栏上方所示，Kubernetes 以 API Server 配合第 4.3.4 节 Raft 共识键值库 `etcd` 作为唯一状态中枢。不同于收到单次告警才动作一次的边沿触发命令式脚本，用户仅在配置清单中提交期望状态 $S_{\text{des}}$（如版本 `v2` 维持 `3` 个就绪副本）；各控制器按水平触发（Level-Triggered）调谐循环（Reconciliation Loop）持续拉取集群实际观测状态 $S_{\text{obs}}$，比对差值 $\text{Diff}(S_{\text{des}}, S_{\text{obs}})$ 并执行幂等增删，即便中途漏收网络事件或控制器重启也能自动收敛自愈。数据面最小共调度单元为容器组（Pod），同组紧密协作的主容器与日志或网格边车容器（Sidecar）共享同一 `pause` 根容器的网络与进程间通信命名空间，经本地回环零跨网通信；容器网络接口（CNI）为每个 Pod 分配跨机扁平直通 IP，容器存储接口（CSI）自动管理跨机重调度时的远程云盘挂载卸载。

为将仓库级计算机利用率推升至 `60%` 以上，Borg 与 Kubernetes 分离了资源请求配额（Requests）与硬上限（Limits），并划分三级服务质量（Quality of Service，简称 QoS）实施在线离线混部（见前图左栏下方）。调度准入仅核对单机已承诺 `requests` 总和不超过物理容量；核心在线服务采用请求等于上限的完全保障级（`Guaranteed`）或允许突发借用的弹性级（`Burstable`），而可重跑的第 4.3.7 节离线批任务采用零配额尽力而为级（`BestEffort`），免费借用在线服务平峰期未用满的闲置空隙（Slack）。当在线波峰引发资源争用时，可压缩资源 CPU 由内核控制组按权重平滑节流；不可压缩资源物理内存一旦总实占越界，节点立即按 `BestEffort` 最先牺牲、超出配额最多的 `Burstable` 次之、`Guaranteed` 最后受保护的严格次序分级驱逐，瞬间归还内存守护在线业务。

此处选取 `16` 核、`64 GiB` 工作节点混部支付（`Guaranteed`，申请 `32 GiB` 实占 `20 GiB`）、信息流（`Burstable`，申请 `16 GiB` 实占 `6 GiB`）与离线训练（`BestEffort`，零配额实占 `24 GiB`）作为示例。之所以选择该配比，是因为它直观展示了离线任务将单机内存实际利用率从 `40.6%`（`26 / 64`）提升至 `78.1%`（`50 / 64`），并在在线流量波峰实占升至 `50 GiB`（总需求 `74 GiB` 超限）时精准驱逐离线任务的过程。以下示意代码取自 `code/web_cloud.py`。

```python
class ClusterNodeQoS:
    """模拟单机基于 Requests 准入以及内存超压时按 QoS 等级驱逐离线任务。"""

    def __init__(self, cpu_cap, mem_cap):
        self.cpu_cap = cpu_cap
        self.mem_cap = mem_cap
        self.pods = {}  # name -> dict(qos, cpu_req, mem_req, cpu_use, mem_use)

    def admit(self, name, qos, cpu_req, mem_req, cpu_use, mem_use):
        """准入阶段仅核对已承诺 Requests 总和是否超出物理容量（BestEffort 为 0）。"""
        req_cpu = sum(p["cpu_req"] for p in self.pods.values()) + cpu_req
        req_mem = sum(p["mem_req"] for p in self.pods.values()) + mem_req
        if req_cpu > self.cpu_cap or req_mem > self.mem_cap:
            return False
        self.pods[name] = {
            "qos": qos,
            "cpu_req": cpu_req,
            "mem_req": mem_req,
            "cpu_use": cpu_use,
            "mem_use": mem_use,
        }
        return True

    def enforce_memory_pressure(self):
        """当实际内存占用超限时，按 BestEffort -> Burstable -> Guaranteed 顺序驱逐。"""
        evicted = []
        while sum(p["mem_use"] for p in self.pods.values()) > self.mem_cap:
            victim = min(
                self.pods.items(),
                key=lambda kv: (QOS_RANK[kv[1]["qos"]], -(kv[1]["mem_use"] - kv[1]["mem_req"])),
            )[0]
            evicted.append(victim)
            del self.pods[victim]
        return evicted
```

经 `code/test.py` 核验，水平触发调谐函数准确替换旧版与未就绪实例以收敛至 `3` 个 `v2` 副本；单机准入在拦截超配额在线容器组的同时放行零配额离线任务，并在内存波峰时唯一驱逐 `train-besteffort`，两项在线容器组安然无恙。

## 无服务器计算

即便使用容器自动扩缩容，传统微服务仍需常驻基线实例等待请求并为低谷空转付费。无服务器计算（Serverless Computing，以 AWS Lambda 与 Google Cloud Functions 为代表）[^serverless-papers]将基础设施管理彻底收归云平台，呈现“函数即服务（Function-as-a-Service，简称 FaaS）配后端托管服务（Backend-as-a-Service，简称 BaaS）”的纯事件驱动模型。“无服务器”的含义是由平台全自动托管服务器生命周期，开发者仅上传事件处理函数；无事件时实例彻底缩容至零（Scale-to-Zero）且零费用，突发高并发时秒级弹出数千隔离实例，按实际执行毫秒数乘内存规格计费。

[^serverless-papers]: 无服务器计算系统综述见 Eric Jonas 等《Cloud Programming Simplified, A Berkeley View on Serverless Computing》（UCB/EECS-2019-3，2019 年）；生产负载特征与自适应预热保活见 Mohammad Shahrad 等《Serverless in the Wild》（USENIX ATC，2020 年）；按需分块加载与快照恢复见 Marc Brooker 等《On-demand Container Loading in AWS Lambda》（USENIX ATC，2023 年）。

缩容至零的核心系统瓶颈是首包冷启动延迟（Cold-Start Latency，见前图右栏上方）。无空闲热实例时，请求关键路径须串行经历调度选址、创建安全沙箱（如引导 Firecracker 微虚拟机）、跨网拉取容器或代码包层以及初始化高级语言运行时与依赖库四个阶段，耗时常达数百毫秒，远超数十毫秒的函数本身。工业界通过三层机制攻克冷启动。第一层是微虚拟机内存快照与按需缺页恢复（如 AWS Lambda SnapStart 与 Catalyzer），发布时预先完成内核引导与运行时库导入并转储内存快照，冷启动时仅用数毫秒恢复寄存器与页表映射，活跃工作集页面由缺页异常结合分块缓存按需拉取（恢复后须立即重置客户机硬件随机数种子与唯一标识以防克隆实例密钥碰撞）；第二层是预热母进程池（Zygote Fork），借第 4.1.9 节写时复制快速派生同语言子进程；第三层是自适应保活窗口（Keep-Alive Window），调用结束后将沙箱在内存冻结保活数分钟（或依据调用间隔直方图主动预热），使后续请求以约 `2 ms` 热启动直接复用。

此处选取 `3600` 秒窗口内三波突发流量（每波 `20` 个间隔 `1` 秒请求，波间静默 `900` 秒，函数纯执行 `50 ms`）作为示例。之所以选择间歇突发序列对比 `350 ms` 完整冷启动与 `28 ms` 微虚拟机快照恢复（配 `60` 秒保活窗口），是因为它能同时量化保活复用、快照提速以及相对常驻虚拟机的成本节省。以下仿真代码取自 `code/web_cloud.py`。

```python
def simulate_serverless_pool(arrival_sec, exec_sec=0.05, keep_alive_sec=60.0,
                             cold_ms=350.0, warm_ms=2.0):
    """按事件时间戳仿真 FaaS 实例池的冷热启动次数、延迟分布与累计驻留实例秒。"""
    idle_pool = []  # 存放各空闲热实例的最后归还时间戳
    latencies_ms = []
    cold_starts = 0
    instance_sec = 0.0

    for t in arrival_sec:
        fresh_pool = []
        for free_since in idle_pool:
            if t - free_since <= keep_alive_sec:
                fresh_pool.append(free_since)
            else:
                instance_sec += keep_alive_sec
        idle_pool = fresh_pool

        if idle_pool:
            free_since = idle_pool.pop()
            instance_sec += (t - free_since) + exec_sec
            latencies_ms.append(warm_ms + exec_sec * 1000.0)
            idle_pool.append(t + exec_sec)
        else:
            cold_starts += 1
            init_sec = cold_ms / 1000.0
            instance_sec += init_sec + exec_sec
            latencies_ms.append(cold_ms + exec_sec * 1000.0)
            idle_pool.append(t + init_sec + exec_sec)

    for _ in idle_pool:
        instance_sec += keep_alive_sec

    latencies_ms.sort()
    return {
        "cold_starts": cold_starts,
        "p99_ms": percentile(latencies_ms, 99),
        "instance_sec": instance_sec,
    }
```

经 `code/test.py` 核验，`60` 秒保活将冷启动从 `60` 次压至每波首包共 `3` 次；引入 `28 ms` 快照恢复后，`p99` 总延迟从 `400.0 ms` 降至 `78.0 ms`，且全小时累计仅消耗 `237.2` 实例秒，不足常驻虚拟机（`3600` 实例秒）的 `6.6%`。

与此同时，无状态短命 FaaS 实例随时冻结且处于网络地址转换之后，不支持实例间直接入站点对点 TCP 互连，跨阶段交换被迫走“读写远端共享存储”的搬运数据到计算模式（Data-Shipping Architecture），且瞬时千级并发函数直连传统数据库易耗尽连接槽（见前图右栏下方）。因此无服务器架构必须配合连接代理池及多级 BaaS 状态底座，用毫秒级临时共享缓存（如 Pocket）传递中间状态，用对象存储（S3）与无服务器键值库（DynamoDB）持久化业务数据，并由状态机工作流编排跨函数事务。至此，中心化云端软件栈全部铺就，第 4.3.9 节将转向去中心化对等系统与分布式操作系统。

## 本节核心问题参考解答

对应开篇学习目标中的五组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于五层无状态网站架构与扇出尾延迟治理，应用层外置全部会话状态使实例等价可替；请求依次经地理就近 DNS 与任播、四层一致性哈希负载均衡、七层 TLS 卸载限流熔断网关进入无状态微服务层，最终访问缓存与分片存储。并行等待 $m$ 个独立子服务时，单节点长尾概率 $p$ 被放大为 $1 - (1 - p)^m$（$p = 0.01, m = 100$ 时达 `63.4%`）；在单服务 `p95` 阈值处向独立副本补发幂等对冲请求或采用跨队列退队的绑定请求，仅增约 `5%` 负载即可显著削平长尾。

关于大规模缓存租约与三大异常防护，旁路缓存由应用在未命中时查库回填、更新数据库后调用删除失效，TAO 等直写图缓存则由代理统管直写与失效广播。旁路缓存借 `64` 位单调租约令牌与冷却窗口，一方面在 `invalidate` 时同步作废在途租约以拒绝迟到旧值回填，另一方面在冷却期内仅放行单次查库以消除热点失效惊群。缓存穿透靠短生存期空值哨兵负缓存与布隆过滤器拦截；缓存雪崩靠基准 TTL 叠加随机抖动打散批量过期，并借有界负载一致性哈希按 $\lceil (1 + \epsilon) L / N \rceil$ 上界将超热键流量顺时针溢出至健康邻分片。

关于仓库级计算机能效、云服务分层与微虚拟机，仓库级计算机借脊叶网池化解耦计算与存储，电能使用效率 $\text{PUE} = P_{\text{机房总输入功率}} / P_{\text{IT 计算设备功率}}$ 越接近 `1.0` 能效越高（先进云机房约 `1.10`），提升多租户利用率是摊薄硬件折旧与电费 TCO 的核心。云服务分为交付虚拟机网络块盘的 IaaS、交付托管数据库中间件的 PaaS 与交付终端软件的 SaaS。AWS Nitro 用专用 DPU 硬件板卡卸载网络存储虚拟化逼近裸机性能；Firecracker 微虚拟机用约五万行 Rust 仅留精简 `virtio` 网块设备，以低于 `5 MiB` 内存和 `125 ms` 内启动兼顾独立内核硬隔离与高密度。

关于集群调度、声明式调谐与 QoS 混部，集群调度从单体打分（Borg）、双层悲观资源邀约（Mesos）演进至共享版本化状态乐观并发（Omega 与 Kubernetes）。Kubernetes 将期望状态存于 Raft 共识库 `etcd`，控制器按水平触发循环比对实际观测状态，驱动共享网络命名空间（CNI 扁平 IP）与存储卷（CSI）的 Pod 幂等收敛。单机按 `requests` 准入保底在线服务，容许零配额 `BestEffort` 离线任务借用闲置资源提高利用率；CPU 争用时按权重节流，内存超压时严格优先驱逐 `BestEffort` 守护在线业务。

关于无服务器冷启动与算力状态解耦，无服务器计算（FaaS 加 BaaS）按事件触发、毫秒级计费并在空闲时缩容至零。冷启动包含调度、建沙箱、拉镜像层与语言运行时初始化四段开销；微虚拟机内存快照按需缺页恢复（恢复后重置随机数与身份）、写时复制母进程池与自适应保活窗口可在极低实例秒成本下压低 `p99` 延迟。因短命函数无本地持久状态且无直接入站互连，跨函数交换呈搬运数据到计算模式，须依托连接代理及临时缓存、对象存储与无服务器键值库等 BaaS 底座托管状态。

## 参考来源

- 麻省理工学院 6.5840（原 6.824）《Distributed Systems》（2024 年春）第 16 讲，大规模网站缓存架构与 Memcache 扩展实践
- Jeffrey Dean 与 Luiz André Barroso，The Tail at Scale，《Communications of the ACM》第 56 卷第 2 期，2013 年，扇出尾延迟放大模型、对冲请求与绑定请求
- Rajesh Nishtala 等，Scaling Memcache at Facebook，《USENIX NSDI 2013》（及 Nathan Bronson 等《TAO》，《USENIX ATC 2013》），旁路缓存租约防脏写防惊群与社交图直写缓存
- Vahab Mirrokni、Mikkel Thorup 与 Morteza Zadimoghaddam，Consistent Hashing with Bounded Loads，《ACM-SIAM SODA 2018》，有界负载一致性哈希与热点顺延溢出
- Luiz André Barroso、Urs Hölzle 与 Parthasarathy Ranganathan，《The Datacenter as a Computer》（第 3 版，Morgan & Claypool，2018 年），仓库级计算机架构、PUE 能效与 TCO 分析
- Alexandru Agache 等，Firecracker, Lightweight Virtualization for Serverless Applications，《USENIX NSDI 2020》，极简微虚拟机设计与多租户安全开销边界
- Abhishek Verma 等，Large-scale cluster management at Google with Borg，《ACM EuroSys 2015》（及 Malte Schwarzkopf 等《Omega》，《ACM EuroSys 2013》），集群调度架构与在线离线混部超卖
- Eric Jonas 等，Cloud Programming Simplified, A Berkeley View on Serverless Computing，UCB/EECS-2019-3，2019 年（及 Mohammad Shahrad 等《Serverless in the Wild》，《USENIX ATC 2020》；Marc Brooker 等《On-demand Container Loading in AWS Lambda》，《USENIX ATC 2023》），无服务器计算模型、保活预热与按需快照加载
