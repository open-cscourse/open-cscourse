"""8.3.5 提示、检索与上下文工程教学示意代码（纯 Python 标准库实现）。

涵盖四个核心系统机制
1. 父子块重叠文档切分器（小块精准检索并回填父块完整指代语境）
2. BM25 稀疏检索、稠密余弦检索、倒数排序融合（RRF）与分段解耦诊断评测
3. 链式块哈希前缀键值缓存模拟器（对比前端动态注入导致缓存雪崩与静态前缀布局）
4. 智能体分层记忆管理器（大块输出外置句柄、滑动摘要、时间衰减情景记忆与语义冲突消解）
"""
from __future__ import annotations

from dataclasses import dataclass
import hashlib
import math
import re

TOKEN_RE = re.compile(r"[a-z0-9]+(?:-[a-z0-9]+)*|[\u4e00-\u9fff]")


def tokenize(text: str) -> list[str]:
    """将中英文与带连字符的型号错误码切分为统一小写词元序列。"""
    return TOKEN_RE.findall(text.lower())


def cosine_sim(u: list[float], v: list[float]) -> float:
    """计算两条稠密嵌入向量的余弦相似度。"""
    dot = sum(a * b for a, b in zip(u, v))
    nu = math.sqrt(sum(a * a for a in u))
    nv = math.sqrt(sum(b * b for b in v))
    return dot / (nu * nv) if nu > 0.0 and nv > 0.0 else 0.0


class ParentChildChunker:
    """父子双层重叠文档分块器，兼顾子块高信噪比检索与父块完整上下文回填。"""

    def __init__(self, parent_words: int = 48, child_words: int = 16, overlap: int = 4) -> None:
        if overlap >= child_words:
            raise ValueError("overlap must be smaller than child_words")
        self.parent_words = parent_words
        self.child_words = child_words
        self.overlap = overlap
        self.parents: dict[str, str] = {}
        self.child_to_parent: dict[str, str] = {}
        self.children: dict[str, str] = {}

    def ingest_document(self, doc_id: str, sections: list[str]) -> list[str]:
        """按结构段落组装父块，并在父块内部以滑动重叠窗口切分子块。"""
        created_children: list[str] = []
        p_idx = 0
        for sec in sections:
            words = sec.split()
            for p_start in range(0, len(words), self.parent_words):
                p_slice = words[p_start : p_start + self.parent_words]
                if not p_slice:
                    continue
                pid = f"{doc_id}#P{p_idx}"
                p_idx += 1
                self.parents[pid] = " ".join(p_slice)
                step = self.child_words - self.overlap
                c_idx = 0
                for c_start in range(0, len(p_slice), step):
                    c_slice = p_slice[c_start : c_start + self.child_words]
                    if not c_slice:
                        continue
                    cid = f"{pid}_C{c_idx}"
                    c_idx += 1
                    self.children[cid] = " ".join(c_slice)
                    self.child_to_parent[cid] = pid
                    created_children.append(cid)
                    if c_start + self.child_words >= len(p_slice):
                        break
        return created_children

    def expand_to_parents(self, ranked_child_ids: list[str], max_parents: int) -> list[str]:
        """按子块排序优先级去重回填完整父块文本，避免同一父块重复挤占窗口。"""
        seen_parents: set[str] = set()
        contexts: list[str] = []
        for cid in ranked_child_ids:
            pid = self.child_to_parent[cid]
            if pid not in seen_parents:
                seen_parents.add(pid)
                contexts.append(self.parents[pid])
                if len(contexts) >= max_parents:
                    break
        return contexts


class BM25Index:
    """基于词频饱和与文档长度归一化的 Okapi BM25 稀疏检索索引。"""

    def __init__(self, docs: dict[str, str], k1: float = 1.5, b: float = 0.75) -> None:
        self.k1 = k1
        self.b = b
        self.doc_tf: dict[str, dict[str, int]] = {}
        self.doc_len: dict[str, int] = {}
        df: dict[str, int] = {}
        for doc_id, text in docs.items():
            toks = tokenize(text)
            tf: dict[str, int] = {}
            for tok in toks:
                tf[tok] = tf.get(tok, 0) + 1
            self.doc_tf[doc_id] = tf
            self.doc_len[doc_id] = len(toks)
            for tok in tf:
                df[tok] = df.get(tok, 0) + 1
        n_docs = max(1, len(docs))
        self.avgdl = sum(self.doc_len.values()) / n_docs
        self.idf = {
            tok: math.log(1.0 + (n_docs - freq + 0.5) / (freq + 0.5))
            for tok, freq in df.items()
        }

    def search(self, query: str, top_k: int) -> list[str]:
        """对查询词元累加饱和词频与逆文档频率乘积，返回得分最高的前 top_k 个文档。"""
        q_toks = tokenize(query)
        scored: list[tuple[float, str]] = []
        for doc_id, tf in self.doc_tf.items():
            dl_norm = 1.0 - self.b + self.b * (self.doc_len[doc_id] / max(1e-9, self.avgdl))
            score = 0.0
            for tok in q_toks:
                f = tf.get(tok, 0)
                if f > 0:
                    score += self.idf.get(tok, 0.0) * (f * (self.k1 + 1.0)) / (f + self.k1 * dl_norm)
            if score > 0.0:
                scored.append((score, doc_id))
        scored.sort(key=lambda item: (-item[0], item[1]))
        return [doc_id for _, doc_id in scored[:top_k]]


def reciprocal_rank_fusion(rank_lists: list[list[str]], k: int = 60) -> list[str]:
    """采用倒数排序融合（RRF）无量纲合并多路检索有序列表。"""
    fused: dict[str, float] = {}
    for ranked in rank_lists:
        for rank_idx, doc_id in enumerate(ranked, start=1):
            fused[doc_id] = fused.get(doc_id, 0.0) + 1.0 / (k + rank_idx)
    ordered = sorted(fused.items(), key=lambda item: (-item[1], item[0]))
    return [doc_id for doc_id, _ in ordered]


class HybridRetriever:
    """结合 BM25 稀疏检索、稠密双编码器余弦检索与 RRF 融合的两阶段检索器。"""

    def __init__(self, docs: dict[str, str], doc_vecs: dict[str, list[float]]) -> None:
        self.docs = docs
        self.doc_vecs = doc_vecs
        self.bm25 = BM25Index(docs)

    def search_dense(self, query_vec: list[float], top_k: int) -> list[str]:
        scored = [(cosine_sim(query_vec, vec), doc_id) for doc_id, vec in self.doc_vecs.items()]
        scored.sort(key=lambda item: (-item[0], item[1]))
        return [doc_id for _, doc_id in scored[:top_k]]

    def search_hybrid(
        self, query: str, query_vec: list[float], coarse_k: int = 20, final_k: int = 5, rrf_k: int = 60
    ) -> list[str]:
        sparse_hits = self.bm25.search(query, top_k=coarse_k)
        dense_hits = self.search_dense(query_vec, top_k=coarse_k)
        return reciprocal_rank_fusion([sparse_hits, dense_hits], k=rrf_k)[:final_k]


def evaluate_rag_stage_metrics(
    retrieved_ids: list[str],
    gold_id: str,
    answer_claims: list[str],
    context_texts: list[str],
) -> dict[str, float]:
    """解耦核算检索阶段召回率、倒数排名与生成阶段事实忠实度。"""
    recall_hit = 1.0 if gold_id in retrieved_ids else 0.0
    rr = 1.0 / (retrieved_ids.index(gold_id) + 1) if gold_id in retrieved_ids else 0.0
    joined_ctx = " ".join(context_texts).lower()
    supported = sum(1 for claim in answer_claims if claim.lower() in joined_ctx)
    faithfulness = supported / len(answer_claims) if answer_claims else 1.0
    return {"recall": recall_hit, "mrr": rr, "faithfulness": faithfulness}


class PrefixCacheSimulator:
    """基于链式块哈希的分页前缀键值缓存命中率与预填充计算量模拟器。"""

    def __init__(self, block_size: int = 16) -> None:
        self.block_size = block_size
        self.cached_blocks: set[str] = set()
        self.total_tokens = 0
        self.hit_tokens = 0

    def process_prompt(self, tokens: list[str]) -> tuple[int, int]:
        """按固定块长计算链式前缀哈希，统计命中词元数与需预填充重算的词元数。"""
        prev_hash = "ROOT"
        prefix_intact = True
        matched = 0
        for start in range(0, len(tokens), self.block_size):
            blk = tokens[start : start + self.block_size]
            if len(blk) < self.block_size:
                break
            raw = f"{prev_hash}|{' '.join(blk)}".encode("utf-8")
            blk_hash = hashlib.sha256(raw).hexdigest()
            if prefix_intact and blk_hash in self.cached_blocks:
                matched += self.block_size
            else:
                prefix_intact = False
                self.cached_blocks.add(blk_hash)
            prev_hash = blk_hash
        self.total_tokens += len(tokens)
        self.hit_tokens += matched
        return matched, len(tokens) - matched

    @property
    def hit_rate(self) -> float:
        return self.hit_tokens / max(1, self.total_tokens)


@dataclass
class EpisodicEntry:
    event_id: str
    summary: str
    vec: list[float]
    timestamp: float


@dataclass
class SemanticTriple:
    subject: str
    predicate: str
    obj: str
    version: int
    active: bool = True


class AgentMemoryManager:
    """融合短期窗口预算控制、大输出外置句柄与外部长期分层记忆的管理器。"""

    def __init__(
        self,
        static_system_prefix: str,
        turn_token_budget: int = 120,
        max_inline_chars: int = 80,
        decay_lambda: float = 0.05,
    ) -> None:
        self.static_system_prefix = static_system_prefix
        self.turn_token_budget = turn_token_budget
        self.max_inline_chars = max_inline_chars
        self.decay_lambda = decay_lambda
        self.rolling_summary = ""
        self.recent_turns: list[str] = []
        self.artifact_store: dict[str, str] = {}
        self.episodic_store: list[EpisodicEntry] = []
        self.semantic_store: list[SemanticTriple] = []

    def append_tool_observation(self, tool_name: str, payload: str) -> str:
        """超长工具返回结果外置到持久化存储，窗口内仅保留轻量引用句柄与头部预览。"""
        if len(payload) > self.max_inline_chars:
            handle = f"art_{len(self.artifact_store) + 1}"
            self.artifact_store[handle] = payload
            preview = payload[:32].replace("\n", " ")
            obs = f"[tool={tool_name} handle={handle} len={len(payload)} preview='{preview}...']"
        else:
            obs = f"[tool={tool_name} output='{payload}']"
        self.recent_turns.append(obs)
        self._compact_if_needed()
        return obs

    def append_turn(self, role: str, content: str) -> None:
        self.recent_turns.append(f"{role} {content}")
        self._compact_if_needed()

    def _compact_if_needed(self) -> None:
        """当动态历史超出词元预算时，将最旧轮次折叠进滑动摘要并保持前端静态前缀不变。"""
        while sum(len(tokenize(t)) for t in self.recent_turns) > self.turn_token_budget and len(self.recent_turns) > 2:
            evicted = self.recent_turns.pop(0)
            key_terms = " ".join(tokenize(evicted)[:8])
            self.rolling_summary = (self.rolling_summary + " | " + key_terms).strip(" |")

    def assemble_context(self, retrieved_snippets: list[str], current_query: str) -> list[str]:
        """按静态前缀置顶、动态历史与检索片段置尾的缓存友好顺序组装运行时上下文。"""
        blocks = [self.static_system_prefix]
        if self.rolling_summary:
            blocks.append(f"[history_digest {self.rolling_summary}]")
        blocks.extend(self.recent_turns)
        if retrieved_snippets:
            blocks.append("[retrieved_evidence " + " ; ".join(retrieved_snippets) + "]")
        blocks.append(f"user {current_query}")
        return blocks

    def add_episode(self, event_id: str, summary: str, vec: list[float], timestamp: float) -> None:
        self.episodic_store.append(EpisodicEntry(event_id, summary, vec, timestamp))

    def retrieve_episodes(
        self, query_vec: list[float], now: float, top_k: int = 2, alpha: float = 0.7
    ) -> list[str]:
        """联合语义余弦相似度与时间指数衰减检索长期情景记忆。"""
        scored: list[tuple[float, str]] = []
        for ep in self.episodic_store:
            sem = cosine_sim(query_vec, ep.vec)
            recency = math.exp(-self.decay_lambda * max(0.0, now - ep.timestamp))
            joint = alpha * sem + (1.0 - alpha) * recency
            scored.append((joint, ep.event_id))
        scored.sort(key=lambda item: (-item[0], item[1]))
        return [eid for _, eid in scored[:top_k]]

    def upsert_fact(self, subject: str, predicate: str, obj: str, version: int) -> None:
        """写入结构化语义三元组时检测同主谓旧事实并将其标记为失效版本。"""
        for item in self.semantic_store:
            if item.subject == subject and item.predicate == predicate and item.active:
                if version >= item.version:
                    item.active = False
                else:
                    return
        self.semantic_store.append(SemanticTriple(subject, predicate, obj, version, active=True))

    def active_facts(self, subject: str) -> dict[str, str]:
        return {t.predicate: t.obj for t in self.semantic_store if t.subject == subject and t.active}
