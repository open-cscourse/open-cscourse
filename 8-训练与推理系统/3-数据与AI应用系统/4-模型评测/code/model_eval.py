"""8.3.4 模型评测教学示意代码 纯 Python 标准库实现"""
import math
import random
from typing import Any


def compute_bpb_and_ppl(
    total_nll_nats: float, num_tokens: int, num_utf8_bytes: int
) -> dict[str, float]:
    """由总负对数似然（奈特）计算每词元困惑度 PPL 与跨词表可比的每字节比特数 BPB。"""
    if num_tokens <= 0 or num_utf8_bytes <= 0 or total_nll_nats < 0.0:
        raise ValueError("词元数与字节数必须为正整数且负对数似然非负")
    nll_per_token = total_nll_nats / num_tokens
    ppl = math.exp(nll_per_token)
    bpb = total_nll_nats / (num_utf8_bytes * math.log(2.0))
    return {
        "nll_per_token": nll_per_token,
        "ppl": ppl,
        "bytes_per_token": num_utf8_bytes / num_tokens,
        "bpb": bpb,
    }


def estimate_pass_at_k(n: int, c: int, k: int) -> float:
    """基于单题 n 次独立采样命中 c 次正确解，计算 pass@k 的无偏组合估计值。"""
    if n < k or k <= 0 or c < 0 or c > n:
        raise ValueError("参数必须满足 n >= k >= 1 且 0 <= c <= n")
    if n - c < k:
        return 1.0
    prod = 1.0
    for i in range(n - c + 1, n + 1):
        prod *= 1.0 - (k / i)
    return 1.0 - prod


def paired_mcnemar_test(
    outcomes_a: list[int], outcomes_b: list[int]
) -> dict[str, float]:
    """对同一题集上两模型的逐题成对正误序列执行配对麦克尼马尔检验与标准误对比。"""
    if len(outcomes_a) != len(outcomes_b) or not outcomes_a:
        raise ValueError("两模型的逐题评测结果长度必须一致且非空")
    n = len(outcomes_a)
    acc_a = sum(outcomes_a) / n
    acc_b = sum(outcomes_b) / n
    n01 = sum(1 for a, b in zip(outcomes_a, outcomes_b) if a == 0 and b == 1)
    n10 = sum(1 for a, b in zip(outcomes_a, outcomes_b) if a == 1 and b == 0)

    se_ind = math.sqrt(acc_a * (1.0 - acc_a) / n + acc_b * (1.0 - acc_b) / n)
    se_paired = math.sqrt(max(0.0, n01 + n10 - ((n01 - n10) ** 2) / n)) / n

    discordant = n01 + n10
    if discordant == 0:
        chi2 = 0.0
        p_value = 1.0
    else:
        chi2 = (max(0.0, abs(n01 - n10) - 1.0) ** 2) / discordant
        p_value = math.erfc(math.sqrt(chi2 / 2.0))
    return {
        "acc_a": acc_a,
        "acc_b": acc_b,
        "diff": acc_b - acc_a,
        "n01": float(n01),
        "n10": float(n10),
        "se_independent": se_ind,
        "se_paired": se_paired,
        "chi2": chi2,
        "p_value": p_value,
    }


def clustered_bootstrap_ci(
    question_rollouts: list[list[int]], num_boot: int = 2000, seed: int = 42
) -> dict[str, float]:
    """以题目为簇开展有放回重采样，估计多采样评测均值与 95% 簇级自助法置信区间。"""
    if not question_rollouts or num_boot <= 10:
        raise ValueError("题目簇非空且重采样次数须大于 10")
    rng = random.Random(seed)
    q_means = [sum(r) / len(r) for r in question_rollouts]
    num_q = len(q_means)
    point_mean = sum(q_means) / num_q

    boot_means: list[float] = []
    for _ in range(num_boot):
        sample_sum = sum(q_means[rng.randrange(num_q)] for _ in range(num_q))
        boot_means.append(sample_sum / num_q)
    boot_means.sort()
    lo_idx = int(0.025 * num_boot)
    hi_idx = min(num_boot - 1, int(0.975 * num_boot))
    mean_b = sum(boot_means) / num_boot
    se_boot = math.sqrt(sum((x - mean_b) ** 2 for x in boot_means) / (num_boot - 1))
    return {
        "mean": point_mean,
        "se_cluster": se_boot,
        "ci95_low": boot_means[lo_idx],
        "ci95_high": boot_means[hi_idx],
    }


def _sigmoid(x: float) -> float:
    if x >= 0.0:
        return 1.0 / (1.0 + math.exp(-x))
    ez = math.exp(x)
    return ez / (1.0 + ez)


def debias_judge_win_rate(
    duels: list[dict[str, float]], len_scale: float = 100.0, l2_reg: float = 1e-3
) -> dict[str, float]:
    """结合正反双向位置交换与长度逻辑回归，计算消除位置及冗长偏见的长度控制胜率。"""
    if not duels:
        raise ValueError("成对评测记录列表不可为空")
    n = len(duels)
    raw_fwd_win = sum(float(d["fwd_a_score"]) for d in duels) / n
    y_swapped = [0.5 * (float(d["fwd_a_score"]) + float(d["rev_a_score"])) for d in duels]
    swapped_win = sum(y_swapped) / n
    z_len = [float(d["len_diff"]) / len_scale for d in duels]

    # 使用牛顿迭代拟合 P(A > B | len_diff) = sigmoid(theta0 + theta_len * z_len)
    theta0 = 0.0
    theta_len = 0.0
    for _ in range(25):
        g0 = 0.0
        g1 = -l2_reg * theta_len
        h00 = -1e-9
        h01 = 0.0
        h11 = -l2_reg
        for y, z in zip(y_swapped, z_len):
            p = _sigmoid(theta0 + theta_len * z)
            w = max(p * (1.0 - p), 1e-9)
            err = y - p
            g0 += err
            g1 += err * z
            h00 -= w
            h01 -= w * z
            h11 -= w * z * z
        det = h00 * h11 - h01 * h01
        if abs(det) < 1e-15:
            break
        d0 = (h11 * g0 - h01 * g1) / det
        d1 = (-h01 * g0 + h00 * g1) / det
        theta0 -= d0
        theta_len -= d1
        if abs(d0) + abs(d1) < 1e-10:
            break

    return {
        "raw_fwd_win_rate": raw_fwd_win,
        "position_swapped_win_rate": swapped_win,
        "lc_win_rate": _sigmoid(theta0),
        "length_slope": theta_len,
    }


def fit_bradley_terry_elo(
    matches: list[tuple[str, str, float]],
    base_elo: float = 1000.0,
    scale: float = 400.0,
    num_iters: int = 200,
) -> dict[str, float]:
    """用极大似然牛顿法全局拟合布拉德利-特里成对比较模型，输出与输入顺序无关的等级分。"""
    if not matches:
        raise ValueError("对局日志列表不可为空")
    models = sorted({m for a, b, _ in matches for m in (a, b)})
    idx = {m: i for i, m in enumerate(models)}
    k = len(models)
    beta = [0.0] * k

    for _ in range(num_iters):
        grad = [0.0] * k
        hess_diag = [-1e-6] * k
        for ma, mb, score_a in matches:
            ia, ib = idx[ma], idx[mb]
            p_ab = _sigmoid(beta[ia] - beta[ib])
            w = max(p_ab * (1.0 - p_ab), 1e-9)
            diff = score_a - p_ab
            grad[ia] += diff
            grad[ib] -= diff
            hess_diag[ia] -= w
            hess_diag[ib] -= w
        max_step = 0.0
        for i in range(k):
            step = grad[i] / hess_diag[i]
            beta[i] -= 0.5 * step
            max_step = max(max_step, abs(0.5 * step))
        mean_b = sum(beta) / k
        beta = [b - mean_b for b in beta]
        if max_step < 1e-11:
            break

    factor = scale / math.log(10.0)
    return {m: base_elo + factor * beta[idx[m]] for m in models}


def incremental_online_elo(
    matches: list[tuple[str, str, float]],
    base_elo: float = 1000.0,
    scale: float = 400.0,
    k_factor: float = 32.0,
) -> dict[str, float]:
    """按对局到达顺序逐步更新在线 Elo 分数，用于对比展示其对输入顺序的敏感性。"""
    ratings: dict[str, float] = {}
    for ma, mb, score_a in matches:
        ra = ratings.get(ma, base_elo)
        rb = ratings.get(mb, base_elo)
        exp_a = 1.0 / (1.0 + 10.0 ** ((rb - ra) / scale))
        ratings[ma] = ra + k_factor * (score_a - exp_a)
        ratings[mb] = rb + k_factor * ((1.0 - score_a) - (1.0 - exp_a))
    return ratings


def compute_psi_drift(
    expected_probs: list[float], actual_counts: list[int], eps: float = 1e-6
) -> dict[str, Any]:
    """计算线上查询特征分桶相对于离线基准分布的群体稳定性指数 PSI 与漂移告警等级。"""
    if len(expected_probs) != len(actual_counts) or not expected_probs:
        raise ValueError("基准分桶概率与线上分桶计数长度必须一致且非空")
    total_actual = sum(actual_counts)
    if total_actual <= 0:
        raise ValueError("线上分桶样本总数必须大于零")

    norm_p = sum(expected_probs)
    p_list = [max(p / norm_p, eps) for p in expected_probs]
    q_list = [max(c / total_actual, eps) for c in actual_counts]

    bucket_contribs = [(q - p) * math.log(q / p) for p, q in zip(p_list, q_list)]
    psi_total = sum(bucket_contribs)
    top_bucket = max(range(len(bucket_contribs)), key=lambda i: bucket_contribs[i])

    if psi_total < 0.10:
        status = "stable"
    elif psi_total < 0.25:
        status = "moderate"
    else:
        status = "critical"
    return {
        "psi": psi_total,
        "status": status,
        "top_drift_bucket": top_bucket,
        "bucket_psi": bucket_contribs,
    }
