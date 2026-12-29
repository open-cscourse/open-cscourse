# 安全基础与攻击案例

## 对抗视角下的系统安全脉络与统领定位

<!-- 大纲 安全目标、威胁模型与设计原则 -->

![](fig/roadmap.svg){width=74%}

随机故障服从独立概率分布，主动智能对手则专攻系统最薄弱边界。本节依次建立威胁模型与八项设计原则、复盘四大跨层攻击案例，并剖析纵深防御与入侵因果溯源。

## 信任边界、最小可信计算基与八项设计原则

![](fig/trust_tcb.svg){width=74%}

安全架构须平衡机密性、完整性与可用性张力，将高危复杂解析器剥离出可信计算基（TCB）关入受限沙箱，在清晰信任边界上依托短小可审计的参考监视器落实完全仲裁与默认拒绝。

## 信任边界完全仲裁与最小权限自动化核验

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

静态策略审计逐一清点跨界通信通道与组件授权矩阵，自动拦截遗留未鉴权调试旁路、通配符默认放行与超出职责所需的冗余特权。

## 攻击杀伤链与四大里程碑跨层突破案例

<!-- 大纲 恶意软件与经典攻击案例 -->

![](fig/attack_cases.svg){width=74%}

完整入侵沿侦察、初始突破、提权、横向移动、持久化与外泄推进；莫里斯蠕虫、震网、供应链投毒与反射放大 DDoS 分别击穿了栈边界、物理气隙监控、依赖签名信任与源地址真实性。

## 纵深防御流水线与入侵检测贝叶斯基率谬误

<!-- 大纲 网络防御与入侵溯源 -->

![](fig/defense_baserate.svg){width=74%}

纵深防御叠加边缘任意播清洗、传输层状态防护与内网零信任逐跳双向认证；在极低攻击基率下须借正交多源关联与低噪声蜜罐化解单路异常检测的告警疲劳。

## 消除半连接队列耗尽的无状态 SYN Cookie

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

服务端将时间槽、MSS 档位与 24 位私钥消息认证码编码进初始序号并发回，在收到合法第三次握手确认前实现零字节半连接状态内存占用。

## 贝叶斯基率谬误与多源正交告警关联核算

$$\text{PPV} = P(A \mid D) = \frac{b\,(1 - \beta)^k}{b\,(1 - \beta)^k + (1 - b)\,\alpha^k}$$

```python
def ids_bayesian_ppv(base_rate: float, tpr: float, fpr: float, stages: int = 1) -> float:
    """计算单路或多路条件独立正交检测器联合告警下的贝叶斯精确率 P(Attack | Alert)。"""
    true_pos = base_rate * pow(tpr, stages)
    false_pos = (1.0 - base_rate) * pow(fpr, stages)
    total_alerts = true_pos + false_pos
    return 0.0 if total_alerts == 0.0 else true_pos / total_alerts
```

当攻击基率 $b = 10^{-5}$ 时，检出率 $99.9\%$、误报率 $0.1\%$ 的单检测器精确率仅 $0.99\%$；串联两路条件独立正交传感器将联合误报率压至 $10^{-6}$ 后，精确率跃升至 $90.89\%$。

## 系统调用因果溯源图的双向追踪与时间剪枝

![](fig/provenance_graph.svg){width=74%}

内核审计钩子将异地只追写事件流组织为进程、文件与套接字因果有向图；反向寻根淘汰派生动作之后才到访的无辜连接，正向染色配合执行单元划分精准圈定污染集合。

## 基于单调时间戳约束的因果溯源算法实现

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

反向遍历仅接纳 $t \le \text{latest}[v]$ 的入边以锁定零号突破套接字，正向遍历自入口沿 $t \ge \text{earliest}[u]$ 的出边锁定全部受污染进程、落地木马与外泄连接。
