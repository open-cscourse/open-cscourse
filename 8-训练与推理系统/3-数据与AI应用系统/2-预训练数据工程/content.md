# 预训练数据工程

按照大语言模型训练缩放定律（scaling laws，模型测试损失随参数量、训练数据量与浮点算力呈幂律下降的经验规律），训练一个百亿至千亿参数的基础模型需要消耗十万亿（$10^{13}$）个词元（token，文本经分词器切分后的最小离散符号单元），对应数百万图形处理器（graphics processing unit，简称 GPU，擅长大规模并行矩阵运算的专用加速芯片）小时的算力投入。没有任何人工精标数据集具备如此庞大的体量，工程团队必须从拍字节（petabyte，简称 PB，等于 $10^{15}$ 字节）级的公开网页抓取归档、开源代码库与学术文献中提炼语料。然而从原始抓取快照走向高信噪比词元序列横亘着四道系统与统计矛盾。第一是噪声泛滥，原始网页中有 85% 至 95% 的字节由导航菜单、广告脚本、关键词拼凑页与乱码碎片构成。第二是组合爆炸，在百亿篇（$N = 10^{10}$）网页上直接做两两近似去重需要 $\binom{N}{2} \approx 5 \times 10^{19}$ 次集合求交，平方级复杂度 $O(N^2)$ 在计算上完全不可行。第三是评测失真与隐私风险，混入训练集的公开测试原题会伪造泛化分数，重复出现的明文邮箱与云端私钥则会诱发模型逐字背诵泄露。第四是稀缺分布瓶颈，代码与数学语料能够显著驱动下游多步推理涌现，但其全网独特存量有限，盲目高倍重复采样会迅速遭遇边际收益指数衰减。现代预训练数据工程正是围绕这四道矛盾，在数万核中央处理器（central processing unit，简称 CPU，擅长复杂分支控制与字符串解析的通用处理器）集群上构建兼顾统计纯度与线性扩展吞吐的离线提纯系统。

## 预训练语料的获取与正文抽取

前沿大语言模型的预训练语料池通常由五类异构数据源汇聚而成。体量居首的是公开网页抓取归档，贡献总词元数的六成至八成，最核心的基础设施是非营利组织 Common Crawl 按月发布的百亿级网页快照，单月压缩体积即达数十至上百太字节（terabyte，简称 TB，等于 $10^{12}$ 字节）。其余四类高信息密度专门数据源包括经开源许可证合规筛查的代码仓库（如 GitHub 与 Software Heritage）、学术预印本与专业书籍（如 arXiv 的 LaTeX 源码包与 PubMed 开放文献）、多语言在线百科，以及技术问答与深度论坛长帖。专门数据源推理链条严密，但其全网独特存量至多在千亿至万亿词元量级；要筹集十万亿词元预算，系统仍须以公开网页归档作为底座，再依靠结构化抽取剥离噪声外壳。

网页抽取的首要抉择体现在 Common Crawl 的两种标准分发格式之间。第一种是网页归档格式（web archive，简称 WARC，完整记录原始网络请求、响应头与未修改网页字节流的标准归档容器），原样保存了超文本传输协议（hypertext transfer protocol，简称 HTTP，浏览器与服务器传输超文本的应用层协议）响应头与超文本标记语言（hypertext markup language，简称 HTML，用嵌套标签描述网页文档结构的标记语言）源码。第二种是网页抽取文本格式（web extracted text，简称 WET，由归档方运行通用脚本剥离全部 HTML 标签后生成的纯文本副本）。尽管 WET 体积缩小逾七成，RefinedWeb、Dolma 与 FineWeb[^832-penedo-fineweb-2024] 等高质量语料工程仍一致弃用 WET 并退回数百 TB 的原始 WARC 重新解析。原因在于粗糙的全局去标签会把导航栏、侧边推荐与正文无差别拼接，同时彻底抹平 `<pre>` 与 `<code>` 节点内的程序缩进层级、破坏表格对齐，并丢失 MathJax 或 MathML 包裹的 LaTeX 数学公式源码，使编程与数理网页退化为破碎字符流，两种路径的差异如下图所示。

![从原始 WARC 响应解析 DOM 树并依据子树文本标签比与超链接密度抽取正文，可避免 WET 全局暴力去标签造成的代码缩进坍塌与公式损毁。](fig/warc_dom_extract.svg){width=92%}

从原始 WARC 恢复正文依托文档对象模型（document object model，简称 DOM，将 HTML 嵌套标签解析为内存中树状节点层级的数据结构）树密度抽取算法，代表实现包括 Trafilatura、JusText 与高速 C++ 库 Resiliparse。解析器容错构建 DOM 树并剪除 `<script>`、`<style>`、`<nav>` 等非正文节点后，在每个候选块级子树（如 `<article>`、`<div>`、`<p>`）上联合核算两项结构指标，即子树内可见文字字节数与标签字节数之比（文本标签密度），以及 `<a>` 锚点内文字占该块总文字长度的比例（超链接文本密度）。导航菜单与页脚友情链接标签嵌套稠密且超链接密度接近 1.0，而正文段落标签稀疏、句长充沛且链接极少；抽取器据此为块节点赋初值，再结合相邻兄弟节点上下文平滑救回夹在长段落间的短小章节标题。遍历 DOM 树时还须挂载结构保护规则，遇到 `<pre>` 与 `<code>` 节点时保留换行与前导空格并转为 Markdown 围栏代码块，遇到数学节点时直接还原底层 LaTeX 公式字符串，单此一步即可剥离逾六成的 HTML 外壳与样板噪声。

## 多级启发式清洗与模型质量过滤

剥离网页排版外壳后，剩余文本仍混杂着搜索引擎优化（search engine optimization，简称 SEO，利用关键词布局迎合搜索引擎排名规则的推广手段）驱动的关键词堆砌内容农场、纯型号价格电商目录、伪装在状态码 200 下的软错误拦截页、编码错乱产生的乱码（mojibake，字节流按错误字符集解码生成的无意义字符）以及海量转载副本。为控制预处理算力成本，数据工程普遍采用“前轻后重、逐级缩量”的五级清洗漏斗，尽早在前段用微秒级廉价算子淘汰八成以上显性垃圾，仅让少量候选进入后段昂贵的全局去重与模型打分，各级留存演进如下图所示。

![五级清洗漏斗按算子单价由轻到重串联，逐级剥离排版样板、混杂语种、关键词农场、重复副本与空洞软文，最终留存约百分之三的高信噪比字节。](fig/cleaning_funnel.svg){width=92%}

紧接 DOM 抽取的第二级漏斗依次执行统一资源定位符（uniform resource locator，简称 URL，标识互联网资源位置与协议的字符串地址）黑名单拦截、UTF-8 损坏编码修复与高吞吐语种识别（language identification，简称 LID，判定文本所属自然语言种类并给出置信度的分类工序）。URL 过滤器比对百万级域名黑名单直接丢弃色情、赌博与恶意钓鱼站点。随后的语种识别需在单颗 CPU 核上达到每秒上万篇的吞吐，工业界广泛采用 fastText 浅层线性分类器。它将文本切分为词与长度 2 至 5 的字符级亚词（subword，词内部的连续字符片段，对拼写变体高度鲁棒），经滚动哈希查表求文档均值池化后，仅做一次小矩阵乘法即输出 176 种语言的后验概率；系统仅保留目标语种置信度高于阈值（如 0.65）的文档并按语种物理分桶。

第三级漏斗是低成本启发式统计规则过滤，代表体系源于 DeepMind Gopher、Google C4 与 FineWeb[^832-penedo-fineweb-2024]。过滤器在单趟线性扫描中检验四组统计阈值。第一是文档长度与平均词长区间，剔除低于 50 词的残片、逾十万词的机器日志及含未解码 Base64 串的词长异常页。第二是句末标点完整度，淘汰无标点的导航词表；FineWeb 消融实验证实，按整篇文档句末标点行占比设置温和下界（如不低于 0.12）显著优于 C4 逐行硬删无标点行，能够避免误删章节标题与代码行。第三是高频停用词（stopwords，如“的”“在”或“the”“to”等高频语法虚词）覆盖度，筛除纯商品编号列表。第四是内部重复度与异常符号密度，一旦单篇内重复行占比超过 30% 或异常非字母数字符号占比超过 25%，即判定为模板垃圾或乱码淘汰，如下面的 `evaluate_heuristic_quality` 函数所示。

```python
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
```

经过全局去重压缩规模后，第五级漏斗引入基于模型的质量过滤清除表面合规但内容空洞的软文。第一条路线是 CCNet 确立的统计语言模型困惑度（perplexity，简称 PPL，衡量语言模型预测文本时的平均分支不确定度）分桶。给定参考语言模型 $P_\theta$，词元序列 $x_{1:T}$ 的困惑度定义为平均负对数似然的指数

$$\text{PPL}(x_{1:T}) = \exp\left(-\frac{1}{T}\sum_{t=1}^{T} \ln P_\theta(x_t \mid x_{<t})\right)$$

工程上常采用高速 5-gram 模型 KenLM 在 CPU 上打分并划分为头、中、尾三分桶，剔除极低困惑度的机械复读套话与极高困惑度的乱码拼凑页，保留中等偏低分桶的流畅正文。第二条路线是在 DataComp-LM[^832-li-dclm-2024] 与 FineWeb-Edu 中表现突出的有监督二分类打分器，以精选问答、教材或大模型按教学推理深度标注的网页为正样本、随机网页为负样本，蒸馏轻量分类器截取高分样本。此处须高度警惕单一参考分布导致的多样性退化。若仅将维基百科奉为唯一正样本并按高阈值硬截断，分类器会极端偏爱客观第三人称百科文风，将真实口语对话、地方方言、小说叙事冲突及含报错草稿的技术排错讨论统统打低分误杀。现代流水线因而构建覆盖百科、文学、多轮对话、代码讨论与数理推导的多元种子正样本，配合分桶温度重采样兼顾知识密度与语体广度。

## 精确子串与近似文档去重

未经跨快照去重的公开网页池中，逾半数词元属于通稿转载、带追踪参数的同站镜像、千万代码文件共享的开源协议头以及跨月重抓静态页。放任大规模重复文本进入训练会带来三重系统危害[^832-lee-dedup-2022]。其一是浪费训练算力与词元预算，迫使集群在高频模板上反复更新梯度而挤占长尾知识学习。其二是诱发逐字背诵（verbatim memorization，模型受简短前缀触发即一字不差输出训练集原片段的现象）；定量研究表明，一段数十词元的文本重复出现十次至百次以上时，模型完整背诵出原文及夹带隐私地址或未公开源码的概率激增十倍至百倍。其三是造成开发验证失真，留出验证集与训练集共享转载副本会使验证困惑度虚假走低。

工业界协同运用精确去重与近似去重消除多粒度冗余。精确去重先对归一化整篇与段落计算 SHA-256 或 xxHash128 摘要保留首份副本；针对嵌在网页内部、未对齐换行符的长共享模板，Katherine Lee 等提出基于后缀数组（suffix array，将长序列全部起始位置的后缀按字典序升序排列后记录起始下标的数组）的跨文档精确子串去重[^832-lee-dedup-2022]。把语料拼接为总长 $L$ 的序列 $T[0..L-1]$ 并建立后缀数组 $\text{SA}$ 后，任何出现至少两次、长度不低于阈值 $L_{\min}$（常取 50 词元）的精确重复子串必然成为某对相邻后缀 $\text{SA}[k-1]$ 与 $\text{SA}[k]$ 的公共前缀；因此只需线性时间构建最长公共前缀（longest common prefix，简称 LCP，记录字典序相邻后缀头部连续相同字符数的数组）并单趟扫描所有 $\text{LCP}[k] \ge L_{\min}$ 的区间，即可在 $O(L)$ 时间内定位挖除任意偏移处的精确长重复片段。

面对改动标题导语、微调句式或附带不同评论区的整篇近似改写网页，则需采用最小哈希加局部敏感哈希（MinHash + locality-sensitive hashing，简称 MinHash-LSH，借随机置换最小元投影与条带分桶让高相似度集合高概率同桶碰撞的近似去重算法）[^832-broder-minhash-1997]，其数据流如下图所示。

![MinHash-LSH 将文档切分为定长词块集合并提取条带化最小哈希签名，任一条带全同即碰撞入桶并经路径压缩并查集裁剪近似重复簇。](fig/minhash_pipeline.svg){width=92%}

算法首先将空白折叠与小写归一化后的文档 $A$ 切分为定长连续词块集合（$n$-gram 集合或 shingle 集）$S(A)$，用交并比定义两篇文档的杰卡德相似度（Jaccard similarity，两个有限集合交集与并集元素个数之比）

$$s = \text{Jaccard}(A, B) = \frac{|S(A) \cap S(B)|}{|S(A) \cup S(B)|} \in [0, 1]$$

为绕开两两求交的 $O(N^2)$ 复杂度，第一步执行最小哈希（MinHash）无偏降维。设在词块全集 $\mathcal{U}$ 上均匀随机抽取排列置换 $\pi$，定义文档最小哈希值为 $m_\pi(A) = \min_{x \in S(A)} \pi(x)$。由于 $\pi$ 完全均匀随机，并集 $S(A) \cup S(B)$ 中每个元素成为整个并集全局最小元 $x^* = \arg\min_{x \in S(A) \cup S(B)} \pi(x)$ 的概率严格相等，皆为 $1 / |S(A) \cup S(B)|$。若 $x^*$ 落在任一侧差集内，两文档最小哈希值必然不等；唯独当全局最小元 $x^*$ 恰好属于交集 $S(A) \cap S(B)$ 时，两文档才会共同取到 $\pi(x^*)$ 而令 $m_\pi(A) = m_\pi(B)$。因交集内共有 $|S(A) \cap S(B)|$ 个互不相交的等概候选，遂严格证得最小哈希无偏碰撞定理

$$\Pr[m_\pi(A) = m_\pi(B)] = \frac{|S(A) \cap S(B)|}{|S(A) \cup S(B)|} = \text{Jaccard}(A, B) = s$$

工程上利用大梅森素数域 $P = 2^{61} - 1$ 上的 $K$ 组独立线性同余哈希函数 $h_k(x) = (a_k \cdot h_0(x) + c_k) \bmod P$ 逼近随机置换，即可把任意长文档压缩为 $K$ 维定长整数签名。

第二步执行条带化局部敏感哈希（banded LSH）。将长度 $K = b \times r$ 的签名均分为 $b$ 个互不重叠的条带（band），每带含连续 $r$ 行（row）签名值，把每带的 $r$ 元组散列分桶，约定只要两篇文档在至少一个条带内的 $r$ 行完全一致（落入同桶），即提取为候选相似对。由各行置换独立且单行相等概率为 $s$ 可知，单带内 $r$ 行全同的概率为 $s^r$，该带未碰撞概率为 $1 - s^r$；全部 $b$ 个独立条带均未碰撞的概率为 $(1 - s^r)^b$。取对立事件即得候选触发精确概率公式

$$P_{\text{cand}}(s) = 1 - (1 - s^r)^b$$

带内 $r$ 行联合匹配的与运算（抑制低相似误碰）同带间任一命中的或运算（拉高近重复召回）将对角直线 $P = s$ 锐化为陡峭的 S 形阶跃曲线，如下图所示。

![条带化局部敏感哈希将单维签名的线性碰撞基准锐化为陡峭的 S 形阶跃触发曲线，借助条带数与每带行数精确调控拐点阈值。](fig/lsh_scurve.svg){width=92%}

利用 $(1 - s^r)^b \approx \exp(-b \cdot s^r)$ 并令指数项 $b \cdot s^r = 1$（对应触发概率 $1 - e^{-1} \approx 0.632$），即解得阶跃拐点阈值 $\tau \approx (1/b)^{1/r}$。收集全部同桶碰撞边后，系统借助带路径压缩的并查集（union-find，近常数时间合并与查询连通分量根节点的数据结构）将传递相似文档归并为重复簇，每簇仅保留首篇代表元，如下面的 `deduplicate` 方法所示。

```python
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
```

以十亿篇（$N = 10^9$）网页取 $K = 100$（$b = 20, r = 5$，每带折叠为 8 B 桶键）核算，全量桶键仅占 $10^9 \times 20 \times 8\ \text{B} \approx 149.01\ \text{GiB}$（二进制吉字节，gibibyte，等于 $2^{30}$ 字节），十余台大内存 CPU 主机即可全速吞吐。其拐点为 $\tau \approx (1/20)^{1/5} \approx 0.549$；异主题网页（$s = 0.20$）误碰率低至 $1 - (1 - 0.20^5)^{20} \approx 0.00638$（低于 0.64%），而近似改写页（$s = 0.85$）召回率高达 $1 - (1 - 0.85^5)^{20} \approx 0.99999$。若希望如 FineWeb 单快照去重那样仅剔除极高重合副本，只需改取 $b = 9, r = 13$ 即可将拐点精确右移至 $\tau \approx 0.844$。

## 基准污染检测与隐私安全过滤

通用去重之外，语料入口还须构建基准评测集去污染（benchmark decontamination，检测并剔除训练语料中与公开评测基准存在字面或语义重合样本的防泄露工序）与隐私安全过滤防线。公开博客、课程讲义与代码刷题库中遍布着 MMLU、GSM8K、HumanEval 等基准原题和题解，一旦混入预训练池被模型记忆，模型凭参数查表即可跑出虚高榜单分，彻底损毁下游评测标尺的客观性。双层去污染与隐私脱敏架构如下图所示。

![双层去污染防线叠加高阶词块精确哈希与多语言向量近邻检索拦截原题与译文泄露，并利用语义占位符原地抹除明文隐私凭证。](fig/decontam_safety.svg){width=92%}

为兼顾十万亿词元吞吐与改写检出率，系统部署双层去污染机制。第一层是 GPT-3、PaLM 与 Llama 确立的归一化高阶词块精确碰撞，将评测题库剥离大小写与标点后建立连续 13-gram 内存违禁哈希表；13 个词元的窗口既规避了短词组对日常固定搭配的误杀，又能高确定性捕获原题转载，命中后整篇丢弃或局部挖除前后各数百词元的上下文窗口，如下面的 `is_contaminated` 方法所示。第二层针对“英文原题被译为中文或重命名函数变量”的跨译文同义改写泄露，调用多语言双编码器配合近似最近邻（approximate nearest neighbor，简称 ANN，在高维向量空间快速检索余弦相似近邻的图或量化索引）向量库召回高相似段落，再经交叉比对精准清除语义等价污染。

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

在隐私与安全合规维度，流水线联合编译为确定性有限自动机（deterministic finite automaton，简称 DFA，每个输入字节仅做一次状态转移、无回溯开销的线性时间正则自动机）的高速正则、局部香农信息熵检测与轻量命名实体识别（named entity recognition，简称 NER，从句子中标注人名与地址边界的序列模型），全面扫描个人身份信息（personally identifiable information，简称 PII，可定位自然人身份或赋予系统访问权限的私密数据与凭证），涵盖电子邮箱、手机号码、身份证号、IPv4 地址以及误提交的云平台访问私钥（如 `sk-` 或 `AKIA` 前缀令牌）。处置上普遍采用 `<EMAIL>`、`<PHONE>`、`<SECRET_KEY>` 语义占位符原地替换（见下面的 `scrub_pii` 函数）；相比整篇删弃或删成空串，原地占位既彻底抹除了明文隐私凭证，又完好保留了头部带维护者邮箱的优质开源代码语法结构。针对违法与恶意内容则执行分级过滤，用权威哈希黑名单零容忍清零严重违法侵害材料，用专门分类器拦截勒索软件载荷与危险品配方，同时豁免正规漏洞防御学术论文以维系模型的正当安全认知能力。

```python
def scrub_pii(text: str) -> tuple[str, int]:
    """用语义占位符原地替换邮箱、电话号码与云密钥凭证，保留上下文语法结构。"""
    out, n1 = _EMAIL_RE.subn("<EMAIL>", text)
    out, n2 = _PHONE_RE.subn("<PHONE>", out)
    out, n3 = _SECRET_RE.subn("<SECRET_KEY>", out)
    return out, n1 + n2 + n3
```

## 数据配比与大规模处理流水线

清洗去重完成后，各数据源沉淀为体量悬殊的干净领域池，通用网页可达十万亿词元，开源代码约五千亿至一万亿词元，数学、科学论文与百科书籍仅数百亿至数千亿词元。数据配比（data mixing，为 $M$ 个领域选定满足 $\sum_{i=1}^M \alpha_i = 1$ 的混合采样权重 $\boldsymbol{\alpha}$ 以控制训练批次构成的优化策略）直接决定同等算力下的能力上限。受控消融证实异构领域间存在显著的跨领域正向迁移，将代码配比从自然存量的不足 3% 主动抬升至 15% 至 25%、将数学与学术文献抬升至 8% 至 15%，不仅提升编程与算术表现，还能大幅强化自然语言多步逻辑推理与工具规划能力，原因在于程序作用域绑定与形式化证明严苛的因果约束在参数层锤炼出了通用的长程符号演绎回路。

然而稀缺优质领域不可无限制提高权重。总训练预算 $D$ 固定时，提高独特词元存量为 $U_i$ 的稀缺域权重意味着重复采样 $R_i = (\alpha_i D)/U_i$ 个轮次（epochs）。Niklas Muennighoff 等确立的数据受限缩放定律[^832-muennighoff-dataconstrained-2023]证明，独特词元重复 $R$ 轮折合的等效独特词元量 $D_{\text{eff}}(U, R)$ 满足指数衰减饱和方程

$$D_{\text{eff}}(U, R) \approx U + U \cdot R_D^* \left(1 - \exp\left(-\frac{R - 1}{R_D^*}\right)\right)$$

经验拟合半衰常数 $R_D^* \approx 4$。重复在 4 轮以内时损失下降接近等量新数据；一旦超过 4 轮继续高倍重复，等效词元量迅速渐近饱和于约 $5U$，边际增益趋零并诱发记忆过拟合，如下图所示。

![稀缺语料超过约四轮重复后等效词元增益迅速渐近饱和，DoReMi 扣除参考模型不可约熵后按超额损失自动向难学高价值领域倾斜权重。](fig/doremi_scaling.svg){width=92%}

为免在千亿主模型上耗资试错，工程上采用一亿至十亿参数的小规模代理模型（proxy model，与主模型同架构分词器、用于低成本探测配比优劣的轻量模型）寻优，代表算法为 DoReMi[^832-xie-doremi-2023] 领域超额损失动态重加权。若直接上调绝对损失 $\ell_{\text{proxy}, i}$ 最高的领域，优化器会被包含大量随机编号与口水废话、固有不可约香农熵极高的低质网页误导。DoReMi 先在基准配比上训练同规模参考模型测出基线损失 $\ell_{\text{ref}, i}$ 以扣除固有不可约熵，再用超出基线的差值定义超额损失 $e_i = \max(0, \ell_{\text{proxy}, i} - \ell_{\text{ref}, i})$，通过乘性指数梯度上升与均匀下界平滑 $\epsilon$ 自动向蕴含丰富可学规律却尚未学透的代码、数学等高超额损失领域倾斜权重，如下面的 `reweight_domain_mixture` 函数所示。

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

在系统落地层，数百 TB 语料流水线依托 Apache Spark、Ray Data 或专用流式库 Datatrove[^832-penedo-fineweb-2024] 运行在数万核 CPU 集群与云对象存储上，并按硬件瓶颈切分为三个物理阶段，如下图所示。

![PB 级分布式流水线按硬件瓶颈切分为无状态窄依赖算子融合、紧凑桶键混洗去重与热桶星形截断，以及列式落盘和预分词零拷贝供数三阶段。](fig/distributed_pipeline.svg){width=92%}

第一阶段无状态流式解析与过滤覆盖 WARC 解压、DOM 抽取、语种分流、启发式规则、PII 脱敏、轻量打分及签名提取；因单篇判定彼此独立，属纯粹窄依赖，引擎执行进程内深度算子融合并以共享内存复用只读分类权重，全程零中间落盘、零跨机通信，吞吐随 CPU 核数线性扩展。第二阶段全局 LSH 混洗去重属宽依赖全对全混洗（all-to-all shuffle，跨节点按哈希键交叉重分布数据的网络通信操作），瓶颈转为跨机架网络与归约内存，须严守两条铁律。一是索引与正文分离，映射端仅发送约 24 B 的紧凑记录 `(band_id, band_hash) -> doc_id`，较原文缩减百倍通信量，算出待删 `doc_id` 位图后再回源流式过滤；二是超级热桶倾斜治理，全网数百万张相同的默认报错页会涌入同一归约节点的单个超级热桶，映射端先开启本地预归约合并同桶项，归约端仅驻留桶内首代表元 `min_doc_id` 并对后续文档流式输出星形边 `(min_doc_id, doc_id)` 即刻释放，将千万级热桶内存严格封顶在 $O(1)$。

第三阶段转向顺序输入输出（input/output，简称 I/O，处理器与外部存储间的数据读写）密集负载，依次完成列式落盘、确定性打乱、预分词打包与血缘登记。干净文档连同源 URL、语种与质量得分按 Apache Parquet 列式压缩分片存储，后续重调阈值或重配比时仅需秒级扫描几个吉字节（gigabyte，简称 GB，等于 $10^9$ 字节）的元数据列而免于解压数十 TB 正文。供数前系统执行跨分片文件随机交错加进程内数 GiB 滑动内存缓冲区的两级确定性全局随机打乱，既打散同站局部相关性稳定梯度收敛，又凭固定随机种子保障故障断点精确续训；随后调用字节对编码（byte-pair encoding，简称 BPE，迭代合并高频相邻字节对构建词表的子词分词算法）离线预分词，以 `<EOS>` 拼接打包为平坦定长 `uint16` 或 `uint32` 二进制块供 GPU 训练节点经 `mmap` 零拷贝读取，并全程登记每个分片的上游快照号、算子代码哈希与打分模型版本血缘账本，支撑突发损失尖峰或版权审计时的分钟级逆向溯源。下表归纳了全链路各工序的资源特征与工程治理机制。

| 流水线工序 | 核心算法与数据结构 | 主导硬件资源特征 | 关键系统风险与工程治理机制 |
|---|---|---|---|
| 正文抽取与语种分流 | DOM 文本标签比抽取、fastText 亚词线性分类 | 纯 CPU 计算密集，窄依赖零跨机通信 | 进程内深度算子融合免落盘，共享内存复用只读分类权重 |
| 启发式与模型质量过滤 | 长度/标点/重复行统计阈值、KenLM 与二分类器 | CPU 与向量指令计算密集 | 前轻后重逐级缩量，多元正样本分桶防单一百科语体退化 |
| 精确子串与近似文档去重 | 后缀数组 LCP 线性扫描、MinHash-LSH 加并查集 | 宽依赖全对全网络 Shuffle 与归约内存 | 索引与正文分离仅混洗紧凑键，预归约加星形连边消解超级热桶 |
| 评测去污染与隐私脱敏 | 归一化 13-gram 哈希表、多语言向量 ANN、DFA 正则 | 内存哈希查表与向量近邻检索混合负载 | 字面加跨译文语义双层拦截，`<EMAIL>` 等原地占位保护代码语法 |
| 配比落盘、打乱与预分词 | DoReMi 超额损失重加权、Parquet 分片、BPE 打包 | 顺序磁盘与对象存储 I/O 带宽密集 | 列式元数据裁剪支撑快速重配比，两级确定性打乱配 `mmap` 零拷贝供数 |

从原始 WARC 响应的 DOM 密度抽取、五级漏斗清洗、线性时间近似去重、双层评测去污染与原地隐私脱敏，直到遵循数据受限缩放定律的领域超额损失动态配比与三阶段分布式流水线，预训练数据工程将嘈杂的公网归档转化为了塑造基础模型参数知识的干净燃料。然而人类互联网自然产出的高推理密度代码与数学独特词元终有存量上限，一旦重复采样触及约四轮的收益饱和拐点，单纯依赖清洗和重加权存量公网语料便难以继续推高推理边界，这正是下一小节依托形式化验证器把关的合成数据系统与后训练数据工程所要突破的核心课题。

## 参考来源

| 来源类型 | 文献或课程名称 | 核心对应内容 |
|---|---|---|
| 高校课程 | 斯坦福大学 CS336《Language Modeling from Scratch》（Percy Liang 与 Tatsunori Hashimoto 主讲，2024 年春）第 13 至第 15 讲 | 网页正文抽取、语种识别、质量分类器、MinHash-LSH 大规模去重、基准去污染与领域配比系统实践 |
| 经典教材 | Jure Leskovec、Anand Rajaraman 与 Jeffrey D. Ullman，《Mining of Massive Datasets》（第 3 版，Cambridge University Press，2020 年）第 3 章《Finding Similar Items》 | 连续词块集合、杰卡德相似度、最小哈希无偏碰撞定理与条带化局部敏感哈希的 S 形阶跃曲线推导 |
| 奠基论文 | Andrei Z. Broder，On the Resemblance and Containment of Documents，《IEEE Compression and Complexity of Sequences》，1997 年 | 网页近似重复集合度量与最小哈希随机置换签名的奠基性算法 |
| 技术报告 | Jack W. Rae 等，Scaling Language Models: Methods, Analysis & Insights from Training Gopher，《arXiv:2112.11446》，2021 年（及 Colin Raffel 等 C4 论文，《JMLR》，2020 年） | Gopher 与 C4 低成本启发式网页统计质量过滤规则体系 |
| 学术论文 | Katherine Lee、Daphne Ippolito、Andrew Nystrom、Chiyuan Zhang、Douglas Eck、Chris Callison-Burch 与 Nicholas Carlini，Deduplicating Training Data Makes Language Models Better，《ACL》，2022 年 | 后缀数组精确长子串去重、MinHash 近似去重及重复语料诱发逐字背诵隐私风险的定量实验 |
| 学术论文 | Guillaume Penedo 等，The FineWeb Datasets: Decanting the Web for the Finest Text Data at Scale，《NeurIPS Datasets and Benchmarks Track》，2024 年 | 十五万亿词元级 WARC 正文抽取、启发式标点规则消融、单快照独立去重与 Datatrove 分布式框架 |
| 学术论文 | Jeffrey Li 等，DataComp-LM: In Search of the Next Generation of Training Sets for Language Models，《NeurIPS Datasets and Benchmarks Track》，2024 年 | 固定训练算力预算下多元正样本轻量质量分类器与去重配比策略的大规模控制变量基准 |
| 学术论文 | Niklas Muennighoff、Alexander M. Rush、Boaz Barak、Teven Le Scao 等，Scaling Data-Constrained Language Models，《NeurIPS》，2023 年 | 独特词元存量受限场景下多轮重复采样边际收益指数衰减的数据受限缩放定律 |
| 学术论文 | Sang Michael Xie 等，DoReMi: Optimizing Data Mixtures Speeds Up Language Model Pretraining，《NeurIPS》，2023 年 | 利用小型参考模型扣除固有不可约熵并按代理模型领域超额损失动态重加权的配比寻优算法 |

[^832-broder-minhash-1997]: Andrei Z. Broder 于 1997 年在《Proceedings of Compression and Complexity of Sequences》发表《On the Resemblance and Containment of Documents》，首次提出将网页转化为连续词块集合并用随机置换最小元素把集合杰卡德相似度无偏转化为定长签名相等概率，奠定了互联网规模近似去重的算法基石。

[^832-lee-dedup-2022]: Katherine Lee 等在 2022 年《ACL》发表《Deduplicating Training Data Makes Language Models Better》，系统证明了公开预训练语料中的大规模重复会浪费训练步数、虚增验证集指标并使模型逐字背诵训练样本的概率激增十倍以上，同时开源了可扩展的后缀数组精确子串去重与 MinHash-LSH 近似去重方案。

[^832-penedo-fineweb-2024]: Guillaume Penedo 等在 2024 年《NeurIPS》发表《The FineWeb Datasets: Decanting the Web for the Finest Text Data at Scale》，基于近百个 Common Crawl 历史快照从原始 WARC 重新提炼了 15 万亿词元开源语料及配套分布式框架 Datatrove，系统披露了各级抽取、启发式过滤与去重的留存率及消融增益。

[^832-li-dclm-2024]: Jeffrey Li 等在 2024 年《NeurIPS》发表《DataComp-LM: In Search of the Next Generation of Training Sets for Language Models》，在固定模型架构与训练浮点预算下对数百种清洗、去重与模型打分策略做了严格控制变量评测，证实多源高质量正样本训练的轻量 fastText 质量二分类器对下游推理表现具有关键贡献。

[^832-muennighoff-dataconstrained-2023]: Niklas Muennighoff 等在 2023 年《NeurIPS》发表《Scaling Data-Constrained Language Models》，将经典 Chinchilla 计算最优缩放定律推广至独特词元存量受限的多轮重复训练场景，定量揭示了重复采样在约 4 轮以内几乎无损、超过 4 轮后边际信息增益呈指数衰减趋零的普遍规律。

[^832-xie-doremi-2023]: Sang Michael Xie 等在 2023 年《NeurIPS》发表《DoReMi: Optimizing Data Mixtures Speeds Up Language Model Pretraining》，提出利用小型参考模型扣除各领域固有不可约熵，再由同规模代理模型按领域超额损失做极小极大指数梯度重加权，以极低试训成本为目标大模型搜索高效领域配比。
