# 提示、检索与上下文工程

## 本节逻辑脉络与核心问题

<!-- 大纲 提示工程 -->

![](fig/roadmap.svg){width=63%}

围绕冻结权重语言模型的运行时上下文窗口入口，本节依次剖析提示工程、混合检索增强生成以及协同前缀键值缓存的上下文与分层记忆架构。

## 微调、提示工程与检索增强边界及思维链机理

![](fig/ft_prompt_rag.svg){width=62%}

微调改写权重固化风格与基础技能，提示工程借前向激活对齐任务契约，RAG 外挂动态可溯源事实；思维链用额外解码步换取有效计算深度。

## 混合检索增强生成与分段解耦评测流水线

<!-- 大纲 检索增强生成 -->

![](fig/hybrid_rag_pipeline.svg){width=62%}

离线执行父子重叠切分与稀疏稠密双路建库；在线经查询改写、BM25 加 ANN 粗排、RRF 无量纲融合与交叉编码器精排，并解耦评测召回与忠实度。

## 父子块去重回填与倒数排序融合实现

::: {.并排 left=52%}
```python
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
```

```python
def reciprocal_rank_fusion(rank_lists: list[list[str]], k: int = 60) -> list[str]:
    """采用倒数排序融合（RRF）无量纲合并多路检索有序列表。"""
    fused: dict[str, float] = {}
    for ranked in rank_lists:
        for rank_idx, doc_id in enumerate(ranked, start=1):
            fused[doc_id] = fused.get(doc_id, 0.0) + 1.0 / (k + rank_idx)
    ordered = sorted(fused.items(), key=lambda item: (-item[1], item[0]))
    return [doc_id for doc_id, _ in ordered]
```
:::

短子块保障检索锐度并按映射去重回填完整父块语境；RRF 仅依整数名次倒数求和，免除 BM25 与稠密余弦跨模型分数校准。

## 前缀键值缓存友好的上下文窗口内存布局

<!-- 大纲 上下文工程与智能体记忆 -->

![](fig/prefix_cache_layout.svg){width=62%}

前端注入动态时间戳会触发链式块哈希自首块级联失配；将静态系统指令与确定性工具定义置顶、动态检索与提问置尾可大幅省去重复预填充。

## 链式块哈希匹配与静态前缀置顶上下文组装

::: {.并排 left=50%}
```python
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
```

```python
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
```
:::

链式哈希要求前驱块完全一致方可复用键值；组装函数将静态前缀严格置顶，把动态摘要、检索证据与当前指令依次置尾。

## 智能体短期工作区与外部长期分层记忆体系

![](fig/agent_memory_hierarchy.svg){width=62%}

窗口内用大输出外置句柄与滞回滑动摘要严控词元预算；窗口外划分为时间衰减情景记忆、结构化三元组语义记忆与操作流程程序性记忆。

## 大块工具输出外置句柄与陈旧事实冲突消解

::: {.并排 left=52%}
```python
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
```

```python
    def upsert_fact(self, subject: str, predicate: str, obj: str, version: int) -> None:
        """写入结构化语义三元组时检测同主谓旧事实并将其标记为失效版本。"""
        for item in self.semantic_store:
            if item.subject == subject and item.predicate == predicate and item.active:
                if version >= item.version:
                    item.active = False
                else:
                    return
        self.semantic_store.append(SemanticTriple(subject, predicate, obj, version, active=True))
```
:::

超长返回物落盘外置仅留 `handle` 引用防窗口膨胀；语义三元组按主谓键将冲突旧版本置为失效，避免新旧矛盾事实同时注入上下文。

## 运行时上下文入口三大技术支柱核心对照

| 工程层级 | 核心系统矛盾 | 关键算法与架构机制 | 配套底层协同与质量防线 |
|---|---|---|---|
| 提示工程 | 冻结权重对齐任务与复杂推理深度受限 | 角色数据定界、思维链与自洽性投票 | 8.2.3 文法约束解码、8.3.4 黄金回归集 |
| 检索增强生成 | 分块语境矛盾、专有名词漏检与精排算力 | 父子重叠分块、BM25 加 ANN 经 RRF 融合加交叉精排 | 8.3.1 向量与图底座、召回与忠实度解耦评测 |
| 上下文与记忆 | 二次方预填充、中间位置凹陷与跨轮遗忘冲突 | 静态前缀置顶追加写、句柄外置、三类长期记忆 | 8.2.2 链式块前缀缓存、时间衰减与冲突失效 |

运行时上下文与分层记忆工作区就绪后，第 8.3.6 节将启动多轮工具调用与环境交互闭环，深入剖析智能体系统架构。
