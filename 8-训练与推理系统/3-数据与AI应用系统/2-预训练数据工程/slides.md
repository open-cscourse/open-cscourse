# 预训练数据工程

## WARC 原始响应与 DOM 树结构化正文抽取
<!-- 大纲 语料抽取与清洗漏斗 -->

![](fig/warc_dom_extract.svg){width=64%}

- 官方预提取的 WET 纯文本无差别剥离全部标签，会把导航栏混入正文并损毁代码缩进与 LaTeX 公式。
- 现代语料工程退回原始 WARC 构建 DOM 树，联合子树文本标签比与超链接密度抽取正文并保护排版语义。

## 前轻后重五级清洗漏斗与留存率演进

![](fig/cleaning_funnel.svg){width=64%}

- 原始互联网抓取中约 85% 至 95% 的字节属于排版样板、SEO 关键词农场、乱码碎片与重复转载副本。
- 清洗算子按单字节开销由轻到重串联，前段微秒级规则拦截显性垃圾，终段模型精筛后仅留存约 3% 字节。

## 启发式统计规则筛查与多元种子打分

::: {.并排 left=55%}
- 单趟线性扫描同步核算文档长度、句末标点行比例、停用词覆盖度、重复行占比与异常符号密度。
- 末端模型打分须采用覆盖百科、文学、对话与代码讨论的多元正样本分桶，防止单一百科偏好误杀非正式语体。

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
:::

启发式统计阈值以极低 CPU 代价剔除模板拼凑农场，将进入后续全局去重与模型推理的文档体量压缩逾八成。

## 最小哈希签名降维与连通分量去重
<!-- 大纲 最小哈希近似去重 -->

![](fig/minhash_pipeline.svg){width=64%}

- 大规模重复语料会浪费训练算力、使训练样本逐字背诵概率激增十倍以上，并造成留出验证集困惑度失真。
- 均匀随机置换下最小哈希碰撞概率严格等于词块集合杰卡德相似度 $s$，条带哈希分桶将平方级比对化为线性扫描。

## 条带化 LSH 的 S 形候选触发概率曲线

![](fig/lsh_scurve.svg){width=64%}

- 将 $K = b \times r$ 维签名切为 $b$ 个条带、每带 $r$ 行，至少一条带完整碰撞的概率锐化为 $P_{\text{cand}}(s) = 1 - (1 - s^r)^b$。
- 调节参数可将阶跃拐点精准定位于 $\tau \approx (1/b)^{1/r}$，兼顾低相似异主题网页零误碰与近似改写页高召回。

## 条带触发概率与并查集裁剪核心实现

::: {.并排 left=55%}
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

任一条带落入同桶的文档对经路径压缩并查集归并为连通分量，每个近似重复簇仅保留首篇或最高质量代表文档。

## 基准评测双层去污染与隐私安全防线
<!-- 大纲 去污染与隐私脱敏 -->

![](fig/decontam_safety.svg){width=64%}

- 公开测试题混入预训练池会导致模型凭参数记忆跑出虚假榜单高分，必须联合 13-gram 字面哈希与多语言向量 ANN 双层清扫。
- 针对个人身份信息采用语义占位符原地替换，同时通过分级安全分类器清零恶意攻击载荷并豁免正规安全防御文献。

## 高阶词块去污染检测与 PII 原地替换

::: {.并排 left=55%}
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

归一化 13-gram 查表高速拦截原题转载，`<EMAIL>` 与 `<SECRET_KEY>` 原地替换在抹除隐私凭证的同时避免误删优质开源代码。

## 稀缺语料重复衰减与超额损失动态配比
<!-- 大纲 动态配比与分布式流水线 -->

![](fig/doremi_scaling.svg){width=64%}

- 主动上调代码与数学配比可向自然语言多步逻辑推理产生正向迁移，但独特语料重复逾 4 轮后边际增益迅速趋零并诱发过拟合。
- DoReMi 先用小型参考模型扣除各领域固有不可约熵，再依据代理模型超额损失自动向尚未学透的高信息领域倾斜采样权重。

## 基于领域超额损失的指数梯度重加权

::: {.并排 left=55%}
- 参考模型基线损失滤除了随机编号与口水废话网页的高固有噪声熵，防止代理模型将算力浪费在不可学噪声上。
- 乘性指数梯度更新配合均匀下界平滑，确保高超额损失领域获得充足采样的同时不令任何基础领域彻底断流。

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
:::

小规模代理模型收敛出的静态领域配比可直接迁移至千亿参数主模型，将配比试错算力开销降低两个数量级以上。

## PB 级预训练语料三阶段分布式流水线

![](fig/distributed_pipeline.svg){width=64%}

- 阶段一融合全部无状态单文档算子并利用共享内存复用分类权重，实现零落盘与零跨机通信的 CPU 核数线性扩展。
- 阶段二分离正文仅混洗 24 B 紧凑桶键并以 `min_doc_id` 星形连边将千万级热桶内存封顶在 $O(1)$，阶段三以 Parquet 与 `mmap` 零拷贝供数。

## 预训练数据处理各阶段资源特征对照

| 流水线工序 | 核心算法机制 | 主导硬件资源特征 | 关键工程治理策略 |
|---|---|---|---|
| 正文抽取与语种分流 | DOM 文本标签比、fastText | 纯 CPU 密集，零跨机通信 | 进程内算子融合、共享内存权重 |
| 启发式与模型精筛 | 统计阈值、KenLM 与分类器 | CPU 与向量指令计算密集 | 前轻后重缩量、多元正样本分桶 |
| 精确与近似去重 | 后缀数组、MinHash-LSH | 全对全网络 Shuffle 与内存 | 仅传紧凑桶键、星形连边消热桶 |
| 去污染与安全脱敏 | 13-gram、向量 ANN、DFA | 内存哈希与近邻索引查表 | 字面加语义双防线、占位保代码 |
| 列式落盘与预分词 | Parquet、两级打乱、BPE | 顺序对象存储 I/O 密集 | `mmap` 零拷贝供数与全链路血缘 |

天然优质人类语料触及约 4 轮重复收益上限后，下一小节将探讨依托验证器把关的合成数据生成系统与后训练对齐数据工程。
