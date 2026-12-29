# 安全基础与攻击案例

## 安全属性张力、威胁模型与最小可信计算基
<!-- 大纲 威胁模型与设计原则 -->

![](fig/trust_tcb.svg){width=64%}

随机硬件故障服从独立概率分布，主动智能对手则专攻全栈最薄弱的跨层假设；机密性、完整性与可用性三项属性在异地多副本与强同步鉴权等设计中存在定量权衡。安全架构须将高风险复杂解析器剥离出可信计算基（TCB）关入受限沙箱，在清晰信任边界上依托精简可审计的参考监视器统一执行访问裁决。

## 经典八项安全系统设计原则与工程防线

| 设计原则 | 核心安全约束机制 | 典型系统架构落地形态 |
| --- | --- | --- |
| 最小权限与特权分离 | 仅授予当前职责必需权限，高危操作须集齐双独立凭证 | 媒体解码子进程无网络与私钥句柄，OpenSSH 无特权解析进程拆分 |
| 完全仲裁与默认拒绝 | 一切跨界请求无遗漏经参考监视器按白名单显式放行 | 清除出厂调试旁路，鉴权异常时向拒绝方向退化并警惕 TOCTOU 竞态 |
| 开放设计与机制经济性 | 安全性仅依赖密钥保密，保持 TCB 极度短小以利同行审计 | 公开密码协议标准，内核参考监视器保持精简以支撑形式化证明 |
| 最小共享与心理可接受性 | 隔离不同信任域共享资源，令安全交互低摩擦符合直觉 | 隔离临时目录与共享缓存侧信道，以硬件通行密钥替代频繁口令轮换 |

八项设计原则共同指向收缩可信计算基与消除隐式跨界通道，任何违背单一原则的便利捷径都会成为主动对手绕过上层防线的突破口。

## 信任边界完全仲裁与最小权限自动化核验

::: {.并排 left=55%}
```python
def audit_trust_boundary(
    channels: list[dict[str, object]],
    granted_perms: dict[str, set[str]],
    required_perms: dict[str, set[str]],
) -> dict[str, object]:
    """核验跨信任边界通道的完全仲裁以及各组件的最小权限与默认拒绝策略。"""
    unmediated = [str(c["name"]) for c in channels if c.get("crosses_boundary") and not c.get("mediated")]
    wildcard = [c for c, g in granted_perms.items() if "*" in g]
    excess = {c: g - required_perms.get(c, set()) - {"*"} for c, g in granted_perms.items()
              if g - required_perms.get(c, set()) - {"*"}}
    ok = not unmediated and not excess and not wildcard
    return {"compliant": ok, "unmediated_channels": unmediated,
            "excess_permissions": excess, "default_allow_components": wildcard}
```

静态策略审计逐一清点跨信任边界的通信通道与各组件授权矩阵，自动检出未经参考监视器核验的遗留调试旁路。

审计函数同时拦截含有通配符 `*` 的默认放行配置以及超出组件职责所需的超额权限，将三项核心设计原则落地为可自动执行的架构门禁。
:::

## 攻击杀伤链与莫里斯互联网蠕虫跨层复盘
<!-- 大纲 跨层突破与攻击案例 -->

| 莫里斯蠕虫突破环节 | 击穿的底层系统假设 | 诱发的跨层连锁后果 |
| --- | --- | --- |
| `fingerd` 调用 `gets()` 栈溢出 | 假设外部网络输入长度不超过 512 字节栈缓冲区 | 536 字节报文越界覆写函数返回地址，劫持指令流派生远端外壳 |
| `sendmail` 默认开启 `debug` 模式 | 假设生产发行版未遗留免鉴权开发调试旁路 | 跳过邮件路由直接向宿主机命令解释器投递远程执行指令 |
| `/etc/passwd` 猜解与 `.rhosts` 互信 | 假设节点间善意协作且弱口令不会招致自动化横向接管 | 顺免密互信清单跨机蔓延，配合七分之一强制重复感染瘫痪约一成全网主机 |

完整入侵沿侦察、初始突破、提权、横向移动、持久化与外泄六阶段杀伤链推进；莫里斯蠕虫警示了数据与控制流混放及遗留默认调试后路的全局破坏力。

## 震网跨越物理气隙与工业传感器回放欺骗

![](fig/stuxnet_airgap.svg){width=64%}

震网依托移动 U 盘与四枚零日漏洞摆渡穿透物理断网的纳坦兹工业内网，指纹识别西门子 Step7 与目标 PLC 后周期性下发 1410 Hz 与 2 Hz 极端变频指令损毁逾千台离心机。在物理破坏期间，恶意代码向控制室大屏循环回放预先录制的 21 秒正常传感器读数，证明同总线数字遥测在控制链失陷后即丧失独立仲裁资格，关键设施必须保留纯硬件机械保护回路。

## 软件供应链投毒与可复现编译校验防线

![](fig/supply_chain_poison.svg){width=64%}

SolarWinds 编译机毫秒级动态换源与 XZ Utils（`liblzma`，CVE-2024-3094）构建脚本混淆借 `IFUNC` 劫持 `sshd` 表明，合法数字签名仅能证明包出自特定签名私钥，无法担保进入签名机前的构建环境无毒。高安全软件体系须维护完整的软件物料清单（SBOM），并依托多方异构隔离环境执行独立可复现编译，确保任何单点打包投毒立即因二进制哈希失配而暴露。

## 伪造源地址反射放大分布式拒绝服务机理

![](fig/reflection_ddos.svg){width=64%}

Mirai 仅凭 62 组出厂默认弱口令便控制逾六十万台物联网终端；攻击者利用无状态 UDP 将 60 字节短查询的源 IP 伪造为受害目标发往开放 DNS 或 NTP 服务器，换回约 50 倍字节放大的响应洪流。两万台仅具 1 Mbps 上行的终端经 50 倍反射汇聚即可制造 1 Tbps 下行峰值流量，防御上须结合接入网 BCP 38（uRPF）源地址真实性过滤与任意播 BGP 全球清洗中心就近稀释。

## 无状态 SYN Cookie 消除半连接内存耗尽
<!-- 大纲 纵深防御与入侵溯源 -->

![](fig/syn_cookie.svg){width=64%}

零信任架构摒弃内网默认可信假设，对东西向微服务调用强制执行双向 mTLS 认证；在传输边界，针对每秒十万伪造 `SYN` 即可占满 256 MB 半连接状态表的洪泛攻击，无状态 SYN Cookie 在收到 `SYN` 时分配 0 字节内存。内核将 5 位慢速时间槽、3 位 MSS 档位与 24 位私钥 HMAC 认证码编码进 32 位服务端初始序号，仅在客户端第三次握手正确带回 `cookie + 1` 并通过校验后才分配连接套接字。

## 无状态 SYN Cookie 令牌编码与校验实现

::: {.并排 left=55%}
```python
def syn_cookie_make(secret: bytes, flow_id: str, client_isn: int, time_slot: int, mss_idx: int) -> int:
    """将时间槽、最大报文段索引与 24 位消息认证码编码为无状态 32 位服务端初始序号。"""
    s5, m3 = time_slot & 0x1F, mss_idx & 0x07
    return (s5 << 27) | (m3 << 24) | _cookie_tag24(secret, flow_id, client_isn, s5, m3)

def syn_cookie_verify(
    secret: bytes, flow_id: str, client_isn: int, ack_num: int, now_slot: int, max_age: int = 2
) -> int | None:
    """收到第三次握手 ACK 时无状态还原并校验令牌，合法则返回客户端通告的 MSS 索引。"""
    cookie = (ack_num - 1) & 0xFFFFFFFF
    s5, m3, tag24 = (cookie >> 27) & 0x1F, (cookie >> 24) & 0x07, cookie & 0xFFFFFF
    if ((now_slot - s5) & 0x1F) > max_age:
        return None
    exp = _cookie_tag24(secret, flow_id, client_isn, s5, m3)
    return m3 if hmac.compare_digest(f"{tag24:06x}", f"{exp:06x}") else None
```

`syn_cookie_make` 按位拼接 5 位时间槽、3 位最大报文段索引与 24 位截断 HMAC，服务端发出 `SYN+ACK` 后无需保留任何半连接控制块。

`syn_cookie_verify` 检查模 32 时间窗口防重放，并以常数时间比对 24 位认证码（盲猜命中率仅 $2^{-24}$），验证通过即还原客户端 MSS 档位。
:::

## 入侵检测贝叶斯基率谬误与正交关联降噪

![](fig/ids_baserate.svg){width=64%}

当攻击先验基率低至 $b = 10^{-5}$（一千万次事件含 100 次真实攻击）时，即便单路异常检测器达到 99.9% 检出率与 0.1% 误报率，近千万正常事件乘出的约一万条假阳性仍会使告警精确率跌至 0.99% 并诱发安全运营中心告警疲劳。串联网络与主机两路条件独立正交传感器可将联合误报率平方压降至 $10^{-6}$（精确率跃升至 90.9%），配合零正常背景流量的内网蜜罐即可获取高置信度入侵警报。

## 多源正交入侵检测告警精确率核算实现

::: {.并排 left=55%}
```python
def ids_bayesian_ppv(base_rate: float, tpr: float, fpr: float, stages: int = 1) -> float:
    """计算单路或多路条件独立正交检测器联合告警下的贝叶斯精确率 P(Attack | Alert)。"""
    true_pos = base_rate * pow(tpr, stages)
    false_pos = (1.0 - base_rate) * pow(fpr, stages)
    total_alerts = true_pos + false_pos
    return 0.0 if total_alerts == 0.0 else true_pos / total_alerts
```

对于 $k$ 路条件独立正交检测器，联合精确率满足 $\text{PPV}_k = b(1-\beta)^k / [b(1-\beta)^k + (1-b)\alpha^k]$，良性背景误报项随级数 $k$ 呈指数衰减。

在 $b = 10^{-5}, 1-\beta = 0.999, \alpha = 10^{-3}$ 下，`stages=1` 精确率仅为 0.99%，升级为 `stages=2` 双源联合裁决后精确率达到 90.90%。
:::

## 系统调用因果溯源有向图与时间剪枝机理

![](fig/provenance_graph.svg){width=64%}

内核审计钩子（Linux Audit 或 eBPF）将实时发往异地只追写哈希链服务器的事件流构建为进程、文件与套接字因果有向图。反向寻根严格要求前驱入边时间戳不晚于后继受控时刻 $t \le \text{latest}[v]$，自动剪枝 $t = 12$ 派生外壳之后在 $t = 16$ 才到访的无辜访客 192.0.2.8 并锁定零号入口 `sock:203.0.113.9`；再按单次请求划分守护进程执行单元并正向染色圈定全部受污染实体。

## 单调时间戳双向因果溯源算法实现

::: {.并排 left=55%}
```python
def trace_provenance(
    events: list[tuple[int, str, str, str]], alert_node: str, alert_time: int
) -> dict[str, object]:
    """按单调时间戳约束在系统调用因果图上执行反向零号入口寻根与正向受污染集合追踪。"""
    ordered = sorted(events, key=lambda e: e[0])
    latest: dict[str, int] = {alert_node: alert_time}
    for _ in range(len(ordered)):
        for ts, src, dst, _ in reversed(ordered):
            if dst in latest and ts <= latest[dst] and ts > latest.get(src, -1):
                latest[src] = ts
    roots = sorted(n for n in latest if n.startswith("sock:"))
    earliest = {r: min(t for t, s, d, _ in ordered if s == r and d in latest and t <= latest[d]) for r in roots}
    for _ in range(len(ordered)):
        for ts, src, dst, _ in ordered:
            if src in earliest and ts >= earliest[src] and ts < earliest.get(dst, ts + 1):
                earliest[dst] = ts
    return {"backward_suspects": sorted(latest), "entry_roots": roots, "contaminated_set": sorted(earliest)}
```

第一轮反向松弛维护每个嫌疑节点对告警产生因果影响的最晚时刻 `latest`，筛出外部套接字作为零号突破入口 `entry_roots`。

第二轮正向松弛自零号入口记录最早感染时刻 `earliest`，放过入侵前读写的良性初始化文件，无遗漏锁定落地木马 `/tmp/drop` 与外泄端点。
:::
