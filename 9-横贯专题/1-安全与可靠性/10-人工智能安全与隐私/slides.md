# 人工智能安全与隐私

## 本节逻辑脉络与核心问题

<!-- 大纲 大模型安全与越狱攻击 -->

![](fig/roadmap.svg){width=74%}

汇合第 8 章大模型系统与第 9.1 节安全基石，本节依次剖析模型固有脆弱机理、模型外确定性防护围栏与可证明数据隐私机制。

## 高维内积对抗微扰放大与表层对齐越狱绕过

![](fig/adv_jailbreak.svg){width=70%}

梯度符号对齐微扰在四千维内积中相干累加翻转预测；后训练对齐仅构筑表层概率拒答面，易被离散梯度后缀与编码诱导穿透。

## 高维线性分类器梯度对齐翻转对比随机微扰

```python
    z_clean = sum(w * x for w, x in zip(weights, x_clean)) + bias
    # 针对正类标签 +1，沿损失下降反方向（即令分类得分极小化）构造 L_inf 扰动
    delta_adv = [-eps if w >= 0.0 else eps for w in weights]
    z_adv = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_adv)) + bias

    rng = random.Random(rng_seed)
    delta_rand = [eps if rng.random() < 0.5 else -eps for _ in weights]
    z_rand = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_rand)) + bias
```

在 $d = 4096, |w_j| = 0.05, \epsilon = 0.03$ 下，随机微扰正负抵消仅波动 $\pm 0.10$，而 FGSM 同向累加偏移 $-6.144$ 直接翻转类别。

## 单一词元流间接提示注入与模型外纵深防御

<!-- 大纲 大模型应用防护与红队测试 -->

![](fig/prompt_injection_defense.svg){width=71%}

系统指令与外部不可信检索文本混同单一词元序列且无硬件 `NX` 位；须靠双模型控制数据隔离与模型外能力凭证网关强制仲裁。

## 模型外确定性能力凭证与人工审批工具网关

```python
    expected = _cap_digest(
        secret_key, cap.session_id, cap.allowed_tools, cap.allowed_domains, cap.high_risk_tools
    )
    if not hmac.compare_digest(cap.mac_hex, expected):
        return "DENIED_INVALID_CAPABILITY"
    if tool_name not in cap.allowed_tools:
        return "DENIED_TOOL_NOT_GRANTED"
    if target_url is not None:
        host = (urllib.parse.urlparse(target_url).hostname or "").lower()
        if not host or host not in cap.allowed_domains:
            return "DENIED_EGRESS_DOMAIN"
    if tool_name in cap.high_risk_tools and not human_approved:
        return "DENIED_HITL_APPROVAL_REQUIRED"
    return "ALLOWED"
```

外部参考监视器核验 HMAC 最小权限令牌、白名单域名与人工确认信号，纵使大模型输出被注入劫持亦可在边界确定性阻断。

## 成员推理损失分离、数据提取与明文梯度反演

<!-- 大纲 联邦学习与模型隐私攻击 -->

![](fig/privacy_attacks.svg){width=71%}

训练成员低损失分布支撑成员推理，前缀采样结合困惑度比值可逐字提取背诵语料；好奇服务器匹配明文梯度即可反演重构本地样本。

## 联邦成对掩码安全聚合与差分隐私训练闭环

![](fig/secagg_dpsgd.svg){width=70%}

成对随机掩码确保单客户端上传向量不可区分且模运算求和精确相消；DP-SGD 借逐样本梯度裁剪与校准高斯噪声框定累积隐私预算。

## 成对随机掩码求和相消与逐样本梯度裁剪实现

::: {.并排 left=50%}
```python
    for i in range(n):
        yi = [v % MOD32 for v in client_vectors[i]]
        for j in range(n):
            if i == j:
                continue
            pair = (min(i, j), max(i, j))
            rij = _prg_mask_vec(pairwise_seeds[pair], round_id, dim)
            sign = 1 if i < j else -1
            yi = [(yi[d] + sign * rij[d]) % MOD32 for d in range(dim)]
        masked_uploads.append(yi)
```

```python
def clip_per_sample_grad(grad: list[float], clip_norm: float) -> list[float]:
    """对单条样本梯度向量执行 L2 范数裁剪，确保单样本最大敏感度严格有界。"""
    norm = _l2_norm(grad)
    scale = max(1.0, norm / clip_norm)
    return [v / scale for v in grad]
```
:::

左栏一加一减派生伪随机掩码使全组模 $2^{32}$ 求和零误差抵消；右栏在加总前逐样本裁剪二范数，防止单条异常样本挟持整批梯度。

## 人工智能安全威胁与可证明隐私防御体系总览

| 安全与隐私维度 | 底层脆弱根源 | 核心攻击手段 | 系统工程与数学根治防线 |
|---|---|---|---|
| 连续特征与表层对齐 | 高维内积累加放大、拒答仅覆盖表层分布 | FGSM 与 PGD 微扰、GCG 越狱后缀、微调剥离 | 对抗训练、自动化对抗红队（兼顾 ASR 与拒答率） |
| 跨通道指令与供应链 | 指令与外部数据同处单一词元流、`pickle` 字节码 | 间接提示注入窃密、休眠后门投毒、反序列化命令 | 双模型控制数据隔离、外部能力凭证沙箱、`safetensors` |
| 训练过程单端梯度 | 明文偏导编码原始激活特征与输入残差 | 分布式与联邦训练梯度反演重构（DLG） | 成对共享种子伪随机掩码安全聚合（SecAgg）、GPU TEE |
| 发布模型个体记忆 | 超大容量参数过拟合长尾与重复训练语料 | 成员推理攻击（MIA、LiRA）、前缀数据提取 | 预训练去重脱敏、逐样本裁剪 DP-SGD 与 RDP 隐私会计 |

至此第 9.1 节十个小节完整收束，所有安全与隐私工程均归结为收缩可信计算基、隔离控制与数据通道以及构筑可证明数学边界。
