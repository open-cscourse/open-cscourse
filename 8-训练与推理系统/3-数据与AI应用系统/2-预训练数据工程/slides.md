# 预训练数据工程

## 本节逻辑脉络与核心问题

<!-- 大纲 预训练语料的获取与清洗 -->

![](fig/roadmap.svg){width=62%}

围绕塑造大模型底层参数知识的离线语料入口，本节依次剖析多级网页抽取清洗、全局近似去重与去污染脱敏，以及领域配比与分布式流水线。

## 多源网页抓取与五级漏斗清洗演进

![](fig/cleaning_funnel.svg){width=63%}

原始网页逾八九成属模板与机器垃圾。流水线按前轻后重依次执行 `DOM` 正文抽取、`fastText` 语种分流、启发式规则、去重及轻量模型精筛。

## 低成本启发式规则筛查核心实现

```python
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
```

单趟扫描即可拦截重复行菜单农场与乱码符号页；后续模型打分须采用多元种子正样本分桶，防范单一百科偏好误伤口语对话与推理草稿。

## MinHash-LSH 条带碰撞与 S 形触发曲线

<!-- 大纲 去重、污染检测与安全过滤 -->

![](fig/minhash_lsh_scurve.svg){width=64%}

最小哈希令单维签名匹配概率严格等于杰卡德相似度 $s$；划分为 $b$ 带每带 $r$ 行后触发概率锐化为 $1 - (1 - s^r)^b$，将平方比对化为线性分桶。

## 条带概率阶跃与并查集连通分量裁剪

::: {.并排 left=46%}
```python
def lsh_candidate_prob(similarity: float, bands: int, rows: int) -> float:
    """计算杰卡德相似度为 s 的文档对在 b 条带、每带 r 行 LSH 下的候选触发概率。"""
    s = min(1.0, max(0.0, similarity))
    return 1.0 - (1.0 - (s**rows)) ** bands


def lsh_inflection_threshold(bands: int, rows: int) -> float:
    """估算条带化 LSH 的 S 形触发曲线阶跃拐点阈值 (1 / b) ** (1 / r)。"""
    return (1.0 / bands) ** (1.0 / rows)
```

```python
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
```
:::

调节 $(b, r)$ 可将阶跃拐点定位于 $(1/b)^{1/r}$；任一条带碰撞的候选对经路径压缩并查集归并为连通分量，每簇仅保留首篇代表文档。

## 基准评测集双层去污染与隐私安全过滤

![](fig/decontam_safety.svg){width=61%}

入口污染会直接报废 8.3.4 出口评测标尺。系统叠加高阶 `13-gram` 碰撞与多语言向量近邻检索拦截原题与译文泄露，并对隐私凭证执行占位脱敏。

## 高阶 n-gram 去污染检测与 PII 占位替换

::: {.并排 left=52%}
```python
    def is_contaminated(self, doc_text: str) -> bool:
        """扫描待检训练文档，一旦命中评测集任意高阶 n-gram 即判定存在评测污染。"""
        toks = _normalize_eval_tokens(doc_text)
        if len(toks) < self.ngram_size:
            return False
        for i in range(len(toks) - self.ngram_size + 1):
            if tuple(toks[i : i + self.ngram_size]) in self.banned_ngrams:
                return True
        return False
```

```python
def scrub_pii(text: str) -> tuple[str, int]:
    """用语义占位符原地替换邮箱、电话号码与云密钥凭证，保留上下文语法结构。"""
    out, n1 = _EMAIL_RE.subn("<EMAIL>", text)
    out, n2 = _PHONE_RE.subn("<PHONE>", out)
    out, n3 = _SECRET_RE.subn("<SECRET_KEY>", out)
    return out, n1 + n2 + n3
```
:::

归一化 `13-gram` 哈希查表高速拦截原题转载；`<EMAIL>` 与 `<SECRET_KEY>` 原地占位替换可在抹除隐私的同时避免误删优质开源代码。

## 领域配比寻优闭环与 PB 级分布式流水线

<!-- 大纲 数据配比与大规模处理流水线 -->

![](fig/mixture_distributed_pipeline.svg){width=61%}

代码与数学语料向逻辑推理产生正向迁移，但受限于约 `4` 轮重复收益上限；底层流水线切分为无状态流式融合、全局混洗去重与列式预分词三阶段。

## 基于领域超额损失的指数梯度动态重加权

```python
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
```

参考模型基线损失扣除不可约噪声熵后，指数梯度自动向高超额损失的难学高价值领域倾斜采样比重，并通过均匀下界平滑防止单域断流。

## 预训练数据处理流水线核心阶段特征对照

| 流水线阶段 | 核心算法机制 | 主导资源特征 | 关键系统治理策略 |
|---|---|---|---|
| 正文抽取与语种分流 | `DOM` 文本标签比、`fastText` | 纯 `CPU` 密集，零跨机通信 | 进程内算子融合、共享内存权重 |
| 启发式与模型精筛 | 统计阈值、`KenLM` 与分类器 | `CPU` 与向量指令计算密集 | 前轻后重缩量、多元正样本分桶 |
| 精确与近似去重 | 后缀数组、`MinHash-LSH` | 全对全网络 `Shuffle` 与内存 | 仅传紧凑桶键、星形截断消热桶 |
| 去污染与安全脱敏 | `13-gram`、向量 `ANN`、`DFA` | 内存哈希与近邻索引查表 | 字面加语义双防线、占位保代码 |
| 列式落盘与预分词 | `Parquet`、两级打乱、`BPE` | 顺序对象存储 `I/O` 密集 | `mmap` 零拷贝供数与全链路血缘 |

天然优质人类语料触及约 `4` 轮重复上限后，第 8.3.3 节将探讨依托验证器把关的合成数据与后训练数据系统。
