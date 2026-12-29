"""9.2.3 基因组分析教学示意代码（纯 Python 标准库实现）。

涵盖五个核心机制模块
1. 滑动窗口 (w, k)-Minimizer 种子草图提取与索引体积压缩核算
2. 伯罗斯-惠勒变换（BWT）与 FM-Index 反向精确搜索（Backward Search）
3. 鸽巢原理 (e + 1) 分段零假阴性预比对过滤与带状 Gotoh 仿射空位动态规划
4. 基于 Phred 碱基质量分数的贝叶斯二倍体基因型似然变异检测
5. 泛基因组有向无环变异图（Variation Graph）拓扑动态规划无偏序列比对
"""
from __future__ import annotations

import math


def extract_minimizers(seq: str, k: int, w: int) -> list[tuple[str, int]]:
    """在长度为 w 个连续 k-mer 的滑动窗口内提取字典序最小代表元（去重保存）。"""
    if k <= 0 or w <= 0 or len(seq) < k + w - 1:
        raise ValueError("序列长度须至少包含一个完整滑动窗口 k + w - 1")
    num_kmers = len(seq) - k + 1
    kmers = [seq[i : i + k] for i in range(num_kmers)]
    selected: list[tuple[str, int]] = []
    last_pos = -1
    for win_start in range(num_kmers - w + 1):
        best_pos = win_start
        best_kmer = kmers[win_start]
        for offset in range(1, w):
            cur_pos = win_start + offset
            if kmers[cur_pos] < best_kmer:
                best_kmer = kmers[cur_pos]
                best_pos = cur_pos
        if best_pos != last_pos:
            selected.append((best_kmer, best_pos))
            last_pos = best_pos
    return selected


def build_fm_index(reference: str) -> dict[str, object]:
    """为参考基因组构造后缀数组、BWT 变换串、累积频次表 C 与前缀秩表 Occ。"""
    if "$" in reference:
        raise ValueError("参考序列内部禁止包含哨兵字符 $")
    text = reference + "$"
    n = len(text)
    sa = sorted(range(n), key=lambda i: text[i:])
    bwt = "".join(text[i - 1] if i > 0 else text[n - 1] for i in sa)

    alphabet = sorted(set(text))
    counts = {ch: text.count(ch) for ch in alphabet}
    c_table: dict[str, int] = {}
    running = 0
    for ch in alphabet:
        c_table[ch] = running
        running += counts[ch]

    occ: dict[str, list[int]] = {ch: [0] * (n + 1) for ch in alphabet}
    for idx, bwt_ch in enumerate(bwt):
        for ch in alphabet:
            occ[ch][idx + 1] = occ[ch][idx] + (1 if bwt_ch == ch else 0)

    return {
        "length": n,
        "sa": sa,
        "bwt": bwt,
        "c_table": c_table,
        "occ": occ,
    }


def fm_backward_search(index: dict[str, object], pattern: str) -> list[int]:
    """利用 FM-Index 在 O(|pattern|) 步内反向精确查找模式串的全部出现位置。"""
    c_table = index["c_table"]  # type: ignore[assignment]
    occ = index["occ"]  # type: ignore[assignment]
    sa = index["sa"]  # type: ignore[assignment]
    low = 0
    high = int(index["length"])  # type: ignore[arg-type]

    for ch in reversed(pattern):
        if ch not in c_table:
            return []
        low = c_table[ch] + occ[ch][low]
        high = c_table[ch] + occ[ch][high]
        if low >= high:
            return []
    return sorted(sa[low:high])


def pigeonhole_filter_candidates(
    reference: str,
    index: dict[str, object],
    read: str,
    max_edits: int,
) -> list[int]:
    """依据鸽巢原理将读段均分为 e + 1 段做精确种子查询，返回零漏报候选起点。"""
    m = len(read)
    parts = max_edits + 1
    if max_edits < 0 or m < parts:
        raise ValueError("读段长度须不小于分段数 e + 1")

    candidates: set[int] = set()
    for p in range(parts):
        seg_start = (p * m) // parts
        seg_end = ((p + 1) * m) // parts
        segment = read[seg_start:seg_end]
        for hit_pos in fm_backward_search(index, segment):
            cand_start = hit_pos - seg_start
            if -max_edits <= cand_start <= len(reference) - m + max_edits:
                candidates.add(max(0, cand_start))
    return sorted(candidates)


def semiglobal_edit_distance(ref_slice: str, read: str) -> int:
    """计算读段在参考窗口内的最小半全局莱文斯坦编辑距离（用于真值核验）。"""
    m = len(read)
    n = len(ref_slice)
    prev = [0] * (n + 1)
    for i in range(1, m + 1):
        curr = [i] + [0] * n
        r_ch = read[i - 1]
        for j in range(1, n + 1):
            cost = 0 if r_ch == ref_slice[j - 1] else 1
            curr[j] = min(
                prev[j - 1] + cost,
                prev[j] + 1,
                curr[j - 1] + 1,
            )
        prev = curr
    return min(prev)


def banded_affine_align(
    ref_slice: str,
    read: str,
    band_width: int,
    match_score: int = 2,
    mismatch_penalty: int = 4,
    gap_open: int = 6,
    gap_extend: int = 1,
) -> dict[str, int]:
    """在主对角线带宽 2w + 1 内执行 Gotoh 三状态仿射空位动态规划比对。"""
    m = len(read)
    n = len(ref_slice)
    neg_inf = -10**9

    m_mat = [[neg_inf] * (n + 1) for _ in range(m + 1)]
    i_mat = [[neg_inf] * (n + 1) for _ in range(m + 1)]
    d_mat = [[neg_inf] * (n + 1) for _ in range(m + 1)]
    m_mat[0][0] = 0

    cells_computed = 1
    for j in range(1, min(n, band_width) + 1):
        d_mat[0][j] = -(gap_open + j * gap_extend)
        m_mat[0][j] = d_mat[0][j]
        cells_computed += 1
    for i in range(1, min(m, band_width) + 1):
        i_mat[i][0] = -(gap_open + i * gap_extend)
        m_mat[i][0] = i_mat[i][0]
        cells_computed += 1

    open_pen = gap_open + gap_extend
    for i in range(1, m + 1):
        j_lo, j_hi = max(1, i - band_width), min(n, i + band_width)
        for j in range(j_lo, j_hi + 1):
            cells_computed += 1
            sub = match_score if read[i - 1] == ref_slice[j - 1] else -mismatch_penalty
            i_mat[i][j] = max(m_mat[i - 1][j] - open_pen, i_mat[i - 1][j] - gap_extend)
            d_mat[i][j] = max(m_mat[i][j - 1] - open_pen, d_mat[i][j - 1] - gap_extend)
            m_mat[i][j] = max(m_mat[i - 1][j - 1] + sub, i_mat[i][j], d_mat[i][j])

    best_end_j = [j for j in range(max(0, m - band_width), min(n, m + band_width) + 1)]
    best_score = max(m_mat[m][j] for j in best_end_j) if best_end_j else neg_inf
    return {
        "best_score": best_score,
        "cells_computed": cells_computed,
        "full_cells": (m + 1) * (n + 1),
    }


def call_diploid_genotype(
    bases: list[str],
    phred_scores: list[int],
    ref_base: str,
    alt_base: str,
    prior_het: float = 0.001,
    prior_hom_alt: float = 0.0005,
) -> dict[str, object]:
    """结合 Phred 质量分数与贝叶斯似然计算二倍体位点基因型后验概率。"""
    if len(bases) == 0 or len(bases) != len(phred_scores):
        raise ValueError("观测碱基列表与质量分数列表须非空且等长")
    prior_hom_ref = 1.0 - prior_het - prior_hom_alt
    priors = {
        ref_base + ref_base: prior_hom_ref,
        ref_base + alt_base: prior_het,
        alt_base + alt_base: prior_hom_alt,
    }
    log_posts = {gt: math.log(p) for gt, p in priors.items()}

    for base, q in zip(bases, phred_scores):
        eps = 10.0 ** (-q / 10.0)
        p_rr = (1.0 - eps) if base == ref_base else (eps / 3.0)
        p_aa = (1.0 - eps) if base == alt_base else (eps / 3.0)
        if base == ref_base or base == alt_base:
            p_ra = 0.5 * (1.0 - eps) + 0.5 * (eps / 3.0)
        else:
            p_ra = eps / 3.0
        log_posts[ref_base + ref_base] += math.log(p_rr)
        log_posts[ref_base + alt_base] += math.log(p_ra)
        log_posts[alt_base + alt_base] += math.log(p_aa)

    max_lp = max(log_posts.values())
    exp_weights = {gt: math.exp(lp - max_lp) for gt, lp in log_posts.items()}
    norm = sum(exp_weights.values())
    posteriors = {gt: val / norm for gt, val in exp_weights.items()}
    best_gt = max(posteriors, key=lambda gt: posteriors[gt])
    err_prob = max(1e-300, sum(v for gt, v in posteriors.items() if gt != best_gt))
    qual_phred = -10.0 * math.log10(err_prob)
    return {
        "best_genotype": best_gt,
        "posteriors": posteriors,
        "qual_phred": qual_phred,
    }


def align_to_variation_graph(
    node_seqs: list[str],
    edges: dict[int, list[int]],
    read: str,
    match_score: int = 2,
    mismatch_penalty: int = 4,
    indel_penalty: int = 3,
) -> dict[str, int]:
    """将有向无环泛基因组变异图展开为拓扑字符图并执行无偏序列比对。"""
    char_bases: list[str] = []
    char_preds: list[list[int]] = []
    node_first: dict[int, int] = {}
    node_last: dict[int, int] = {}

    in_deg = {u: 0 for u in range(len(node_seqs))}
    for u, nbrs in edges.items():
        for v in nbrs:
            in_deg[v] = in_deg.get(v, 0) + 1
    topo: list[int] = []
    ready = sorted(u for u, d in in_deg.items() if d == 0)
    while ready:
        u = ready.pop(0)
        topo.append(u)
        for v in edges.get(u, []):
            in_deg[v] -= 1
            if in_deg[v] == 0:
                ready.append(v)
                ready.sort()
    if len(topo) != len(node_seqs):
        raise ValueError("变异图必须为有向无环图")

    incoming_nodes: dict[int, list[int]] = {u: [] for u in range(len(node_seqs))}
    for u, nbrs in edges.items():
        for v in nbrs:
            incoming_nodes[v].append(u)

    for u in topo:
        seq = node_seqs[u]
        for idx, ch in enumerate(seq):
            cid = len(char_bases)
            char_bases.append(ch)
            if idx == 0:
                node_first[u] = cid
                preds = [node_last[p] for p in incoming_nodes[u]]
            else:
                preds = [cid - 1]
            char_preds.append(preds)
        node_last[u] = len(char_bases) - 1

    g_len = len(char_bases)
    m = len(read)
    neg_inf = -10**9
    dp = [[0] * g_len] + [[neg_inf] * g_len for _ in range(m)]

    for i in range(1, m + 1):
        r_ch = read[i - 1]
        for c in range(g_len):
            sub = match_score if r_ch == char_bases[c] else -mismatch_penalty
            best = -(i - 1) * indel_penalty + sub
            for p in char_preds[c]:
                best = max(best, dp[i - 1][p] + sub, dp[i][p] - indel_penalty)
            best = max(best, dp[i - 1][c] - indel_penalty)
            dp[i][c] = best

    return {
        "best_score": max(dp[m]),
        "graph_chars": g_len,
    }
