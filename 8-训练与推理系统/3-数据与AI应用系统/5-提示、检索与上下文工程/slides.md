# 提示、检索与上下文工程

## 冻结权重模型的知识适配边界
<!-- 大纲 提示工程 -->

![](fig/adaptation_paths.svg){width=64%}

- 监督微调通过离线梯度更新改写权重增量 $\Delta\theta$，擅长内化稳定行文语气与专项技能，但难以附带原文出处或按用户身份做权限隔离。
- 提示工程与检索增强生成保持模型参数 $\theta$ 完全冻结，分别依托前向激活对齐任务契约、依托外部动态索引供给可溯源私域事实。

## 思维链计算深度扩展与自洽性投票

![](fig/cot_self_consistency.svg){width=64%}

- 思维链引导模型显式生成 $m$ 个中间推理词元并写回键值缓存，将单拍固定的 $O(L)$ 前向电路深度扩展为 $O(m \cdot L)$ 有效串行深度。
- 自洽性解码以非零温度并行采样多条推理链并对最终答案执行多数表决，配合有限状态机或上下文无关文法掩码保障零语法解析错误。

## 父子块双层重叠切分与语境回填
<!-- 大纲 检索增强生成 -->

![](fig/parent_child_chunking.svg){width=64%}

- 单层分块过短易丢失设备主语与前置条件，分块过长则会在向量池化时稀释核心命题特征并迅速挤占上下文窗口。
- 父子双层索引在完整语境父块内以重叠窗口切出短子块建库，在线命中短子块后按映射字典去重回填单个完整父块。

## 混合粗排、倒数排序融合与两阶段精排漏斗

![](fig/hybrid_rag_funnel.svg){width=64%}

- BM25 稀疏倒排索引精准锚定专有型号与报错码，双编码器稠密向量检索捕获零实词重合的同义改写，经倒数排序融合无量纲合并候选。
- 千万级子块库先经毫秒级粗排收敛至 100 条候选，再由交叉编码器以 11.3 TFLOP 算力执行全词元注意力精排，并解耦评测召回率与忠实度。

## 父子块去重回填与倒数排序融合实现

::: {.并排 left=55%}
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

左栏按子块名次去重回填父块以消除同源重复；右栏仅依各路正整数名次倒数求和，免除异构检索器的跨模型分数量纲校准。

## 长上下文位置偏差与首尾双端锚定
<!-- 大纲 上下文工程与智能体记忆 -->

![](fig/lost_in_middle_curve.svg){width=64%}

- 超长上下文除面临 $O(S^2 \cdot d)$ 预填充算力与解码显存带宽压力外，还呈现首尾高敏感、中段准确率下跌 15 至 30 个百分点的 U 型凹陷。
- 上下文编排须经精排严控注入片段数量以维持高信噪比，将核心系统准则置于首部，并将最高分黄金证据紧贴尾部当前提问放置。

## 链式块哈希前缀键值缓存的内存布局

![](fig/prefix_cache_layout.svg){width=64%}

- 分页前缀键值缓存采用链式块哈希 $h_i = \text{Hash}(h_{i-1} \parallel T_i)$ 寻址，首块拼入动态时间戳会令后方全部静态指令与工具块级联失配。
- 按由静到动顺序将静态指令与确定性排序的工具置顶、追加写历史置次席、动态证据与提问置尾，二十轮会话可削减逾 93% 预填充算力。

## 链式块哈希匹配与静态置顶组装实现

::: {.并排 left=55%}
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

左栏揭示前驱块一旦失配则后续块全部退出缓存复用；右栏严格将不可变静态前缀置顶，把摘要、检索证据与当前提问依次追加于尾部。

## 智能体短期工作区与外部长期分层记忆

![](fig/agent_memory_hierarchy.svg){width=64%}

- 短期工作记忆将超长工具输出外置落盘仅留轻量句柄，并采用高低水位滞回滑动摘要批量折叠旧轮次，保护相邻压缩间隔内的缓存命中。
- 外部持久化长期记忆划分为联合时间指数衰减的情景记忆、存储主谓宾三元组的语义记忆与固化标准操作流程的程序性记忆。

## 大载荷外置句柄与陈旧事实冲突消解实现

::: {.并排 left=55%}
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

左栏将超限工具载荷落盘并以 `handle` 引用替代内联全文；右栏按主谓复合键将冲突旧事实置为失效，防止新旧矛盾记录同时进入上下文。

## 运行时上下文与记忆工程核心机制对照

| 工程层级 | 核心系统矛盾 | 关键算法与架构机制 | 底层引擎协同与质量防线 |
|---|---|---|---|
| 提示工程 | 冻结权重任务对齐与单拍推理深度受限 | 角色数据定界、思维链与自洽性投票 | 有限状态机文法掩码、黄金回归评测集 |
| 检索增强生成 | 分块语境冲突、专有码漏检与精排算力 | 父子重叠分块、双路 RRF 融合加交叉精排 | 向量与图存储底座、召回与忠实度解耦探针 |
| 上下文与记忆 | 二次方预填充、中段凹陷与旧事实冲突 | 静态置顶追加写、外置句柄与三类长期记忆 | 链式块哈希前缀缓存、时间衰减与版本失效 |

运行时指令契约、混合检索漏斗与分层记忆底座就绪后，第 8.3.6 节将闭合多轮工具执行与环境观察回路，展开智能体系统架构。
