"""9.1.10 人工智能安全与隐私教学示意代码。

纯 Python 标准库实现五项核心机理模拟与定量核算函数
1. 高维线性分类器 FGSM 无穷范数梯度对齐扰动对比随机噪声翻转决策边界
2. 面向间接提示注入防护的外部确定性能力凭证（Capability）与人工审批工具网关
3. 基于交叉熵损失阈值的成员推理攻击（MIA）真假阳性率与攻击优势度评估
4. 联邦学习成对共享种子伪随机掩码安全聚合协议（求和模运算精确抵消）
5. 逐样本梯度 L2 范数裁剪对比错误批均值裁剪的敏感度界、DP-SGD 噪声注入与精确 RDP 隐私预算核算
"""
from __future__ import annotations

import dataclasses
import hashlib
import hmac
import math
import random
import urllib.parse

MOD32 = 1 << 32


def _sigmoid(z: float) -> float:
    if z >= 0.0:
        return 1.0 / (1.0 + math.exp(-z))
    ez = math.exp(z)
    return ez / (1.0 + ez)


def fgsm_linear_flip(
    weights: list[float],
    bias: float,
    x_clean: list[float],
    eps: float,
    rng_seed: int = 42,
) -> dict[str, float | int | bool]:
    """模拟高维线性分类器在无穷范数预算 eps 下沿梯度符号方向叠加扰动的累加翻转效应。"""
    if len(weights) != len(x_clean) or eps < 0.0:
        raise ValueError("权重与输入维度须一致且扰动预算须非负")
    z_clean = sum(w * x for w, x in zip(weights, x_clean)) + bias
    # 针对正类标签 +1，沿损失下降反方向（即令分类得分极小化）构造 L_inf 扰动
    delta_adv = [-eps if w >= 0.0 else eps for w in weights]
    z_adv = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_adv)) + bias

    rng = random.Random(rng_seed)
    delta_rand = [eps if rng.random() < 0.5 else -eps for _ in weights]
    z_rand = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_rand)) + bias

    max_abs_delta = max((abs(d) for d in delta_adv), default=0.0)
    return {
        "dim": len(weights),
        "max_abs_delta": max_abs_delta,
        "z_clean": z_clean,
        "prob_pos_clean": _sigmoid(z_clean),
        "z_rand": z_rand,
        "prob_pos_rand": _sigmoid(z_rand),
        "z_adv": z_adv,
        "prob_pos_adv": _sigmoid(z_adv),
        "flipped_by_fgsm": (z_clean > 0.0) and (z_adv < 0.0),
        "flipped_by_random": (z_clean > 0.0) and (z_rand < 0.0),
    }


@dataclasses.dataclass(frozen=True)
class ToolCapability:
    """绑定会话允许工具集、出站域名白名单与不可伪造认证标签的能力凭证。"""
    session_id: str
    allowed_tools: frozenset[str]
    allowed_domains: frozenset[str]
    high_risk_tools: frozenset[str]
    mac_hex: str


def _cap_digest(
    secret_key: bytes,
    session_id: str,
    allowed_tools: frozenset[str],
    allowed_domains: frozenset[str],
    high_risk_tools: frozenset[str],
) -> str:
    payload = "|".join([
        session_id,
        ",".join(sorted(allowed_tools)),
        ",".join(sorted(allowed_domains)),
        ",".join(sorted(high_risk_tools)),
    ]).encode("utf-8")
    return hmac.new(secret_key, payload, hashlib.sha256).hexdigest()


def issue_tool_capability(
    secret_key: bytes,
    session_id: str,
    allowed_tools: set[str],
    allowed_domains: set[str],
    high_risk_tools: set[str],
) -> ToolCapability:
    """由模型外部可信控制面签发最小权限能力凭证。"""
    ft, fd, fh = frozenset(allowed_tools), frozenset(allowed_domains), frozenset(high_risk_tools)
    tag = _cap_digest(secret_key, session_id, ft, fd, fh)
    return ToolCapability(session_id, ft, fd, fh, tag)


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


def evaluate_loss_mia(
    member_losses: list[float],
    non_member_losses: list[float],
    threshold: float,
) -> dict[str, float]:
    """评估基于交叉熵损失阈值的成员推理攻击检出率、误报率与攻击优势度。"""
    if not member_losses or not non_member_losses:
        raise ValueError("成员与非成员损失列表均不能为空")
    tpr = sum(1 for v in member_losses if v <= threshold) / len(member_losses)
    fpr = sum(1 for v in non_member_losses if v <= threshold) / len(non_member_losses)
    advantage = tpr - fpr
    balanced_acc = 0.5 * (tpr + (1.0 - fpr))
    return {
        "tpr": tpr,
        "fpr": fpr,
        "advantage": advantage,
        "balanced_acc": balanced_acc,
    }


def _prg_mask_vec(shared_seed: bytes, round_id: int, dim: int) -> list[int]:
    out: list[int] = []
    for idx in range(dim):
        msg = f"r={round_id}|k={idx}".encode("ascii")
        digest = hmac.new(shared_seed, msg, hashlib.sha256).digest()
        out.append(int.from_bytes(digest[:4], "little"))
    return out


def secagg_pairwise_sum(
    client_vectors: list[list[int]],
    pairwise_seeds: dict[tuple[int, int], bytes],
    round_id: int = 1,
) -> dict[str, list[list[int]] | list[int] | bool]:
    """模拟联邦学习成对随机掩码安全聚合协议，验证单客户端掩码不可区分且总和精确抵消。"""
    n = len(client_vectors)
    if n < 2:
        raise ValueError("安全聚合至少需要两个参与客户端")
    dim = len(client_vectors[0])
    masked_uploads: list[list[int]] = []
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
    return {
        "masked_uploads": masked_uploads,
        "aggregated": agg_masked,
        "plain_sum": agg_plain,
        "exact_match": agg_masked == agg_plain,
    }


def _l2_norm(vec: list[float]) -> float:
    return math.sqrt(sum(v * v for v in vec))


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


def compare_per_sample_vs_batch_clip(
    base_grads: list[list[float]],
    outlier_grad: list[float],
    clip_norm: float,
) -> dict[str, float]:
    """对比增删单条异常大梯度样本时，逐样本裁剪同错误先求均值再裁剪在总和敏感度上的差异。"""
    dim = len(outlier_grad)
    # 正确方式 先逐样本裁剪再求和，增删一条样本对梯度总和的 L2 改变量绝不超过 clip_norm
    sum_ps_base = [0.0] * dim
    for g in base_grads:
        cg = clip_per_sample_grad(g, clip_norm)
        for d in range(dim):
            sum_ps_base[d] += cg[d]
    co = clip_per_sample_grad(outlier_grad, clip_norm)
    sum_ps_with = [sum_ps_base[d] + co[d] for d in range(dim)]
    ps_sum_diff = _l2_norm([sum_ps_with[d] - sum_ps_base[d] for d in range(dim)])

    # 错误方式 先对批次求平均（或求和）再裁剪，单条极端样本可翻转整批方向并产生随批大小放大的总和偏移
    b0 = len(base_grads)
    b1 = b0 + 1
    mean_b0 = [sum(g[d] for g in base_grads) / b0 for d in range(dim)]
    mean_b1 = [(sum(g[d] for g in base_grads) + outlier_grad[d]) / b1 for d in range(dim)]
    c_mean0 = clip_per_sample_grad(mean_b0, clip_norm)
    c_mean1 = clip_per_sample_grad(mean_b1, clip_norm)
    naive_sum_diff = _l2_norm([b1 * c_mean1[d] - b0 * c_mean0[d] for d in range(dim)])
    return {
        "per_sample_sum_sensitivity": ps_sum_diff,
        "naive_batch_sum_shift": naive_sum_diff,
    }


def _rdp_subsampled_gaussian(sample_rate: float, noise_multiplier: float, alpha: int) -> float:
    """精确计算整数阶 alpha 下泊松子采样高斯机制的单步瑞利差分隐私（RDP）散度。"""
    log_terms: list[float] = []
    for k in range(alpha + 1):
        log_comb = math.lgamma(alpha + 1) - math.lgamma(k + 1) - math.lgamma(alpha - k + 1)
        log_p = (alpha - k) * math.log(1.0 - sample_rate) + (k * math.log(sample_rate) if k > 0 else 0.0)
        moment = k * (k - 1) / (2.0 * noise_multiplier * noise_multiplier)
        log_terms.append(log_comb + log_p + moment)
    m = max(log_terms)
    lse = m + math.log(sum(math.exp(t - m) for t in log_terms))
    return lse / (alpha - 1)


def account_dpsgd_epsilon(
    sample_rate: float,
    noise_multiplier: float,
    steps: int,
    delta: float,
    max_alpha: int = 128,
) -> dict[str, float | int]:
    """利用瑞利差分隐私矩会计核算 T 步子采样 DP-SGD 的累积隐私预算 epsilon。"""
    if not (0.0 < sample_rate < 1.0) or noise_multiplier <= 0.0 or steps <= 0 or not (0.0 < delta < 1.0):
        raise ValueError("采样率、噪声乘子、步数与失败概率参数须在合法区间")
    best_eps = float("inf")
    best_alpha = 2
    for alpha in range(2, max_alpha + 1):
        rdp_total = steps * _rdp_subsampled_gaussian(sample_rate, noise_multiplier, alpha)
        eps = rdp_total + math.log(1.0 / delta) / (alpha - 1)
        if eps < best_eps:
            best_eps = eps
            best_alpha = alpha
    return {"epsilon": best_eps, "best_alpha": best_alpha}
