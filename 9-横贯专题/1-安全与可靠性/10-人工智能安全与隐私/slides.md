# 人工智能安全与隐私

## 对抗样本的高维几何与维度放大
<!-- 大纲 对抗样本、投毒与越狱 -->

![](fig/adv_geometry.svg){width=54%}

高维线性内积中随机符号微扰正负抵消仅按 $\sqrt{d}$ 波动，而沿梯度符号对齐的 FGSM 与 PGD 微扰在全维度同向累加按 $d$ 放大，极小无穷范数改动即可跨越决策边界。

## 高维线性分类器梯度对齐翻转实现

::: {.并排 left=58%}
```python
    z_clean = sum(w * x for w, x in zip(weights, x_clean)) + bias
    # 针对正类标签 +1，沿损失下降反方向（即令分类得分极小化）构造 L_inf 扰动
    delta_adv = [-eps if w >= 0.0 else eps for w in weights]
    z_adv = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_adv)) + bias

    rng = random.Random(rng_seed)
    delta_rand = [eps if rng.random() < 0.5 else -eps for _ in weights]
    z_rand = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_rand)) + bias
```

在 $d = 4096$、$|w_j| = 0.05$、$\epsilon = 0.03$ 下，随机噪声仅造成约 0.10 波动，FGSM 同向累加产生 $-6.144$ 偏移直接将预测翻转为高置信误判。
:::

## 供应链数据投毒与休眠后门触发器

![](fig/poison_backdoor.svg){width=54%}

仅向公开抓取语料或微调集注入 0.01% 至 0.1% 带生僻触发词的脏样本，即可在常规基准与安全抽检零暴露的前提下于生产环境定向激活木马行为。

## 表层对齐越狱绕过与间接提示注入
<!-- 大纲 提示注入与确定性纵深防御 -->

![](fig/jailbreak_prompt_inj.svg){width=54%}

后训练对齐仅构筑表层拒答面，易被 GCG 离散后缀与分布外编码穿透；系统指令与外部检索数据混处无硬件 NX 隔离的单一词元流，使无辜用户智能体沦为困惑的代理人。

## 模型外纵深防御与双模型隔离架构

![](fig/prompt_defense_camel.svg){width=54%}

概率模型自身不能充当安全边界，须以双模型隔离（CaMeL）物理分离特权规划器与零工具权限受限阅读器，再经模型外确定性网关、沙箱与严格 CSP 阻断越权与外链泄密。

## 确定性能力凭证与人工审批工具网关

::: {.并排 left=58%}
```python
def enforce_agent_tool_call(
    secret_key: bytes,
    cap: ToolCapability,
    tool_name: str,
    target_url: str | None = None,
    human_approved: bool = False,
) -> str:
    """在模型外部执行确定性工具调用仲裁，阻断间接提示注入诱导的越权调用与数据外传。"""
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

外部参考监视器按常数时间核验 HMAC 能力令牌、工具集与出站域名白名单，对转账与删库等不可逆动作强制施加带外人工审批（HITL）。
:::

## 自动化对抗红队评测与权重供应链安全

| 安全环节 | 核心威胁与盲区 | 工程度量与根治规范 |
|---|---|---|
| 自动化对抗红队 | 静态敏感词库与手工题库迅速过拟合失效 | 攻击模型自动变异试探 + 独立裁判打分，兼顾攻击成功率（ASR）与良性过度拒答率帕累托前沿 |
| 权重反序列化 | Python `pickle` 经 `__reduce__` 在加载瞬间执行任意命令 | 弃用可执行字节码（历史文件强制 `weights_only=True`），迁移零代码 `safetensors` 与 `mmap` |
| 权重发布溯源 | 镜像篡改或第三方托管平台静默替换后门权重 | 加载前强制核验 SHA-256 哈希摘要与透明日志数字签名（Sigstore） |

安全防线既要覆盖在线推理交互，也要把住上线前对抗压测与权重装载的供应链入口。

## 成员推理攻击与黑盒训练数据提取
<!-- 大纲 训练数据隐私攻击与差分隐私 -->

![](fig/privacy_mia_extract.svg){width=54%}

模型对重复与长尾语料的逐字记忆造成成员低损失分离（支撑 MIA 与 LiRA），配合前缀采样与困惑度比值可逐字提取隐私；协作训练中明文梯度更可直接优化反演原始样本。

## 差分隐私理论与 DP-SGD 训练闭环

![](fig/dpsgd_pipeline.svg){width=54%}

差分隐私限定增删单条记录对输出分布的影响不超过 $e^\epsilon$ 倍加 $\delta$；DP-SGD 借逐样本梯度二范数裁剪、校准高斯噪声与 RDP 矩会计给出可证明预算上界，并具后处理不变性。

## 逐样本梯度裁剪与 DP-SGD 更新实现

::: {.并排 left=58%}
```python
def clip_per_sample_grad(grad: list[float], clip_norm: float) -> list[float]:
    """对单条样本梯度向量执行 L2 范数裁剪，确保单样本最大敏感度严格有界。"""
    norm = _l2_norm(grad)
    scale = max(1.0, norm / clip_norm)
    return [v / scale for v in grad]


def dp_sgd_step(
    per_sample_grads: list[list[float]],
    clip_norm: float,
    noise_multiplier: float,
    rng: random.Random,
) -> list[float]:
    """执行一步标准 DP-SGD 更新计算，依次完成逐样本裁剪、求和加校准高斯噪声与批平均。"""
    if not per_sample_grads or clip_norm <= 0.0 or noise_multiplier < 0.0:
        raise ValueError("梯度批次非空且裁剪阈值须为正数")
    batch_size = len(per_sample_grads)
    dim = len(per_sample_grads[0])
    clipped_sum = [0.0] * dim
    for g in per_sample_grads:
        cg = clip_per_sample_grad(g, clip_norm)
        for d in range(dim):
            clipped_sum[d] += cg[d]
    noise_std = noise_multiplier * clip_norm
    return [(clipped_sum[d] + rng.gauss(0.0, noise_std)) / batch_size for d in range(dim)]
```

严禁先求批均值再整体裁剪（单条异常样本会使敏感度随批大小失控）；工程上常用公开预训练叠加私有 LoRA 与幽灵裁剪兼顾精度和显存。
:::

## 联邦安全聚合与隐私保护学习权衡
<!-- 大纲 联邦安全聚合与密码学隐私计算 -->

![](fig/crypto_ppml_tradeoff.svg){width=54%}

SecAgg 以成对伪随机掩码一加一减隐藏单端梯度并在模求和时精确抵消；MPC、FHE 与机密 GPU TEE 在通信轮次、算力倍率与硬件信任根之间呈现鲜明工程权衡。

## 成对随机掩码模求和抵消与全节收束

::: {.并排 left=58%}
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

    agg_masked = [sum(masked_uploads[i][d] for i in range(n)) % MOD32 for d in range(dim)]
    agg_plain = [sum(client_vectors[i][d] for i in range(n)) % MOD32 for d in range(dim)]
```

安全聚合封堵传输期单端梯度反演，叠加差分隐私保护最终发布权重；全节安全原则归结为最小可信计算基、控制数据分离与可证明数学边界。
:::
