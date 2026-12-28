"""8.3.2 预训练数据工程教学示意代码（纯 Python 标准库实现）。

涵盖启发式质量过滤与个人身份信息（PII）脱敏、MinHash + 条带化 LSH 近似文档去重
与连通分量裁剪、高阶 n-gram 基准评测集去污染检测，以及领域超额损失动态配比重加权。
"""
from __future__ import annotations

import hashlib
import math
import random
import re

_MERSENNE_61 = (1 << 61) - 1
_EMAIL_RE = re.compile(r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b")
_PHONE_RE = re.compile(r"(?<!\d)(?:\+?\d{1,3}[-\s])?(?:1[3-9]\d{9}|\d{3}[-\s]\d{3,4}[-\s]\d{4})(?!\d)")
_SECRET_RE = re.compile(r"\b(?:sk-[A-Za-z0-9]{16,}|AKIA[0-9A-Z]{16})\b")


def evaluate_heuristic_quality(
    text: str,
    min_chars: int = 50,
    max_dup_line_ratio: float = 0.30,
    max_symbol_ratio: float = 0.25,
) -> tuple[bool, dict[str, float]]:
    """按文档长度、重复行占比与异常符号密度执行低成本启发式质量筛查。"""
    lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
    char_cnt = sum(len(ln) for ln in lines)
    if not lines or char_cnt < min_chars:
        return False, {"chars": float(char_cnt), "dup_line_ratio": 1.0, "symbol_ratio": 1.0}
    seen: set[str] = set()
    dup_lines = 0
    for ln in lines:
        if ln in seen:
            dup_lines += 1
        else:
            seen.add(ln)
    dup_ratio = dup_lines / len(lines)
    abnormal = sum(1 for ch in text if not (ch.isalnum() or ch.isspace() or ch in "，。、；？！,.!?;:'\"()-"))
    sym_ratio = abnormal / max(1, len(text))
    passed = dup_ratio <= max_dup_line_ratio and sym_ratio <= max_symbol_ratio
    return passed, {"chars": float(char_cnt), "dup_line_ratio": dup_ratio, "symbol_ratio": sym_ratio}


def scrub_pii(text: str) -> tuple[str, int]:
    """用语义占位符原地替换邮箱、电话号码与云密钥凭证，保留上下文语法结构。"""
    out, n1 = _EMAIL_RE.subn("<EMAIL>", text)
    out, n2 = _PHONE_RE.subn("<PHONE>", out)
    out, n3 = _SECRET_RE.subn("<SECRET_KEY>", out)
    return out, n1 + n2 + n3


def extract_char_ngrams(text: str, n: int = 5) -> set[str]:
    """将空白折叠并小写归一化后提取定长字符 n-gram 集合。"""
    norm = re.sub(r"\s+", " ", text.strip().lower())
    if len(norm) < n:
        return {norm} if norm else set()
    return {norm[i : i + n] for i in range(len(norm) - n + 1)}


def jaccard_similarity(set_a: set[str], set_b: set[str]) -> float:
    """计算两个非空有限集合的精确杰卡德相似度 |A & B| / |A | B|。"""
    if not set_a and not set_b:
        return 1.0
    union_sz = len(set_a | set_b)
    return len(set_a & set_b) / union_sz if union_sz else 0.0


def lsh_candidate_prob(similarity: float, bands: int, rows: int) -> float:
    """计算杰卡德相似度为 s 的文档对在 b 条带、每带 r 行 LSH 下的候选触发概率。"""
    s = min(1.0, max(0.0, similarity))
    return 1.0 - (1.0 - (s**rows)) ** bands


def lsh_inflection_threshold(bands: int, rows: int) -> float:
    """估算条带化 LSH 的 S 形触发曲线阶跃拐点阈值 (1 / b) ** (1 / r)。"""
    return (1.0 / bands) ** (1.0 / rows)


class MinHashLSHDeduplicator:
    """基于普适哈希最小签名、条带化局部敏感哈希分桶与并查集连通分量的近似去重器。"""

    def __init__(self, bands: int = 20, rows: int = 5, ngram_size: int = 5, seed: int = 42) -> None:
        self.bands = bands
        self.rows = rows
        self.num_perm = bands * rows
        self.ngram_size = ngram_size
        rng = random.Random(seed)
        self.coeffs = [
            (rng.randrange(1, _MERSENNE_61), rng.randrange(0, _MERSENNE_61))
            for _ in range(self.num_perm)
        ]

    def minhash_signature(self, shingles: set[str]) -> list[int]:
        """对 n-gram 集合提取 K = b * r 维定长最小哈希签名向量。"""
        if not shingles:
            return [_MERSENNE_61] * self.num_perm
        base_hashes = [
            int.from_bytes(hashlib.blake2b(sh.encode("utf-8"), digest_size=8).digest(), "little")
            & _MERSENNE_61
            for sh in shingles
        ]
        return [min((a * h + c) % _MERSENNE_61 for h in base_hashes) for a, c in self.coeffs]

    def deduplicate(
        self, docs: list[tuple[str, str]]
    ) -> tuple[list[tuple[str, str]], dict[str, str]]:
        """执行条带哈希碰撞与并查集连通分量合并，每个近似重复簇仅保留首篇代表文档。"""
        n_docs = len(docs)
        parent = list(range(n_docs))

        def find(x: int) -> int:
            while parent[x] != x:
                parent[x] = parent[parent[x]]
                x = parent[x]
            return x

        buckets: dict[tuple[int, tuple[int, ...]], int] = {}
        for idx, (_, text) in enumerate(docs):
            sig = self.minhash_signature(extract_char_ngrams(text, self.ngram_size))
            for b in range(self.bands):
                band_key = (b, tuple(sig[b * self.rows : (b + 1) * self.rows]))
                first_idx = buckets.get(band_key)
                if first_idx is None:
                    buckets[band_key] = idx
                else:
                    ra, rb = find(first_idx), find(idx)
                    if ra != rb:
                        parent[max(ra, rb)] = min(ra, rb)

        kept = [docs[i] for i in range(n_docs) if find(i) == i]
        rep_map = {docs[i][0]: docs[find(i)][0] for i in range(n_docs)}
        return kept, rep_map


def _normalize_eval_tokens(text: str) -> list[str]:
    """将英文字母数字词块与单个汉字统一拆分为小写归一化词元序列。"""
    return re.findall(r"[a-z0-9]+|[\u4e00-\u9fff]", text.lower())


class NgramDecontaminator:
    """基于归一化高阶 n-gram 哈希索引的基准评测集去污染检测器。"""

    def __init__(self, benchmark_prompts: list[str], ngram_size: int = 13) -> None:
        self.ngram_size = ngram_size
        self.banned_ngrams: set[tuple[str, ...]] = set()
        for prompt in benchmark_prompts:
            toks = _normalize_eval_tokens(prompt)
            for i in range(max(0, len(toks) - ngram_size + 1)):
                self.banned_ngrams.add(tuple(toks[i : i + ngram_size]))

    def is_contaminated(self, doc_text: str) -> bool:
        """扫描待检训练文档，一旦命中评测集任意高阶 n-gram 即判定存在评测污染。"""
        toks = _normalize_eval_tokens(doc_text)
        if len(toks) < self.ngram_size:
            return False
        for i in range(len(toks) - self.ngram_size + 1):
            if tuple(toks[i : i + self.ngram_size]) in self.banned_ngrams:
                return True
        return False

    def filter_corpus(
        self, docs: list[tuple[str, str]]
    ) -> tuple[list[tuple[str, str]], list[str]]:
        """批量剔除命中评测集污染的训练文档，返回干净语料列表与被拦截文档编号。"""
        clean: list[tuple[str, str]] = []
        removed_ids: list[str] = []
        for doc_id, text in docs:
            if self.is_contaminated(text):
                removed_ids.append(doc_id)
            else:
                clean.append((doc_id, text))
        return clean, removed_ids


def reweight_domain_mixture(
    weights: list[float],
    proxy_losses: list[float],
    ref_losses: list[float],
    step_size: float = 1.0,
    smoothing: float = 0.05,
) -> list[float]:
    """依据代理模型相对参考基线的领域超额损失执行指数梯度配比重加权与均匀平滑。"""
    n_dom = len(weights)
    excess = [max(0.0, lp - lr) for lp, lr in zip(proxy_losses, ref_losses)]
    unnorm = [w * math.exp(step_size * ex) for w, ex in zip(weights, excess)]
    total = sum(unnorm)
    normed = [u / total for u in unnorm] if total > 0.0 else [1.0 / n_dom] * n_dom
    return [(1.0 - smoothing) * p + smoothing / n_dom for p in normed]
