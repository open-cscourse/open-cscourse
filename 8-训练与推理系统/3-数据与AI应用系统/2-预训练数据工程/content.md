# 预训练数据工程

在第 8.3.1 节剖析过关系表、列式分析文件与向量近邻索引等持久化数据底座之后，本小节正式踏入塑造大语言模型底层参数知识的离线训练语料入口。依据第 8.1.1 节介绍的训练代价与缩放定律，训练一个百亿至千亿参数的前沿基础模型通常需要消耗十万亿（$10^{13}$）词元（Token）量级的文本序列，对应数百万图形处理器（Graphics Processing Unit，简称 GPU）小时的算力投入。没有任何单一人工精标数据集具备如此庞大的体量，现代预训练语料的绝大多数词元取自公开互联网网页抓取、开源代码仓库与学术文献归档。然而原始互联网数据充斥着网页排版模板、机器拼凑广告、海量转载副本、公开评测题泄露以及明文个人隐私凭证，超过八九成的原始抓取字节无法直接用于训练。如何在拍字节（Petabyte，简称 PB）级的嘈杂归档上设计高吞吐、可扩展且数学边界清晰的清洗、去重、去污染与领域配比系统，直接决定了千卡算力最终转化为泛化推理水平还是沦为对垃圾模板的死记硬背。

为便于初学者建立清晰的系统坐标，本小节预先明确三点约定。第一，执行网页解析、哈希签名提取、跨网混洗去重与预分词打包的通用计算服务器统称为中央处理器（Central Processing Unit，简称 CPU）主机；内存缓冲区与分片块大小采用基于 $2^{10}$ 的二进制前缀（如 `64 MiB`、`4 GiB`），原始抓取归档规模与词元总数引述采用十进制前缀（如 `100 TB`、`15` 万亿词元）。第二，分布式流水线的阶段切分与容错承接第 4.3.7 节窄依赖算子融合与宽依赖全对全混洗（All-to-All Shuffle），清洗产物的列式压缩分片与跨译文去污染依托第 8.3.1 节 Apache Parquet 存储及近似最近邻向量索引，下游衔接第 8.3.3 节合成数据增补并守卫第 8.3.4 节基准评测的客观有效，隐私脱敏与第 9.1.10 节人工智能安全与隐私前后呼应。第三，配套仓库路径 `code/pretrain_data_pipeline.py` 提供了纯 Python 标准库编写的教学示意代码，涵盖启发式质量筛查、个人身份信息占位脱敏、最小哈希加条带化局部敏感哈希近似去重、高阶 $n$-gram 基准去污染以及领域超额损失动态配比重加权，全部结论均可经 `code/test.py` 直接运行核验。全节按从单文档抽取清洗、到跨文档全局去重与安全去污染、再到宏观领域配比与分布式执行架构的脉络递进展开，逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕从数百 TB 原始互联网抓取中提炼十万亿词元级高质量预训练语料这一核心系统命题，第一部分剖析多源抓取归档构成以及从 DOM 树正文抽取、语种识别、启发式规则到轻量模型困惑度打分的多级清洗漏斗；第二部分推导精确长子串去重与 MinHash-LSH 条带化近似文档去重的概率边界，并建立基准评测集双层去污染与个人身份信息占位脱敏防线；第三部分揭示跨领域正向迁移、数据受限多轮重复衰减规律、基于超额损失的代理模型动态配比寻优以及 PB 级三阶段分布式数据处理架构。](fig/roadmap.svg){width=95%}

全节第一部分将剖析现代预训练语料的多源组成与原始网页噪声根源，拆解由文档对象模型文本密度抽取、高吞吐亚词特征语种识别、低成本启发式统计规则以及轻量语言模型质量打分器串联而成的多级清洗漏斗，阐明保留数学公式与代码块缩进的必要性，并揭示单一百科参考分布引发的语体多样性偏差。

第二部分将阐明预训练语料中大规模重复文本在算力浪费、逐字背诵隐私泄露与验证失真三方面的系统危害，对比基于后缀数组与滚动哈希的精确子串去重，从 $n$-gram 集合的杰卡德相似度出发完整推导最小哈希无偏碰撞定理及条带化局部敏感哈希的 S 形候选触发概率公式，详解高阶 $n$-gram 与语义嵌入双层评测去污染，并分析个人身份信息原地占位替换与有害内容分级过滤策略。

第三部分将转向宏观数据配比与大规模分布式系统工程，分析代码与数学语料对逻辑链条推理的正向迁移以及稀缺语料多轮重复采样下的边际收益衰减定律，介绍小规模代理模型消融与基于超额损失的动态重加权算法，最后结合分布式计算引擎拆解无状态流式融合、全局混洗去重热桶治理、列式分片落盘、两级确定性打乱、预分词打包与全程数据血缘追踪的工程实现。

读完本小节，读者应当能够说明原始网页抓取无法直接训练的原因及多级清洗漏斗各层的设计分工，并指出过度依赖单一百科分布做模型打分的潜在偏差；能够解释重复语料的系统危害，独立推导最小哈希碰撞概率与条带化局部敏感哈希触发概率公式 $P_{\text{cand}}(s) = 1 - (1 - s^r)^b$ 及拐点阈值，区分精确去重与近似去重、字面去污染与跨译文语义去污染以及占位脱敏与整篇删弃的优劣；能够阐述数据受限多轮重复的收益衰减规律与领域超额损失重加权原理，并剖析 PB 级数据处理流水线在无状态过滤、全局混洗去重与列式预分词三个阶段的计算、内存与网络特征（正文末尾附有简明参考解答，供学完对照自检）。

## 预训练语料的获取与清洗

前沿大语言模型的预训练语料池通常由五类异构数据源汇聚而成。体量居首的是公开互联网网页归档，贡献了总词元数的六成至八成，最核心的基础设施是非营利组织 Common Crawl 自 2008 年起按月发布的百亿级网页抓取快照，单月压缩体积即达数十至上百太字节（Terabyte，简称 TB）。其余四类高信息密度专门数据源包括经开源许可证合规筛查的公开代码仓库（如 GitHub 与 Software Heritage）、学术论文与专业书籍（如 arXiv 的 `LaTeX` 源码包与 PubMed 开放文献）、多语言在线百科全书，以及精选技术问答与论坛长帖。专门数据源单篇逻辑严密、推理密度高，但其全网总存量至多在千亿至万亿词元量级；要凑齐十万亿词元级别的预训练预算，工程团队仍须以公开网页抓取作为底座，再借严苛的多级清洗从中提纯人类知识。

理解网页清洗工程的起点在于区分 Common Crawl 的两种标准分发格式。第一种是网页归档格式（Web ARChive，简称 `WARC`），完整保存了超文本传输协议（Hypertext Transfer Protocol，简称 HTTP）响应头与原始超文本标记语言（Hypertext Markup Language，简称 HTML）字节流。第二种是网页抽取文本格式（Web Extracted Text，简称 `WET`），由归档方预先运行通用脚本剥离全部 HTML 标签生成的纯文本。现代高质量语料工程（如 RefinedWeb、Dolma 与 FineWeb[^832-penedo-fineweb-2024]）一致弃用体积更小的 `WET` 并回退到数百 TB 的原始 `WARC` 重新解析，原因在于粗糙的全局去标签会把顶部导航栏、侧边推荐与正文无差别拼接，同时彻底毁掉 `<pre><code>` 标签内的程序缩进层级、表格对齐关系以及 `<math>` 或 MathJax 脚本包裹的 `LaTeX` 数学公式源码，使技术网页退化为无法编译与推导的破碎字符。

即便从原始 `WARC` 出发，未经清洗的网页仍有 `85%` 至 `95%` 的字节属于噪声。第一类是网页样板噪声（Boilerplate），商业网页普遍被站内导航菜单、注册按钮、侧边推荐栏、页脚版权声明与隐私弹窗包裹，样板字符数常超过核心正文数倍。第二类是搜索引擎优化（Search Engine Optimization，简称 SEO）驱动的机器内容农场（Content Farm），用模板批量堆砌热门关键词骗取搜索点击却毫无连贯语义，以及仅含价格型号的电商目录清单。第三类是协议软错误页（伪装在 `200 OK` 下的找不到页面提示与验证码拦截页）、字符集错乱导致的乱码（Mojibake）与截断残片。第四类是全网大量的同源镜像与通稿转载。为控制预处理算力成本，数据系统普遍采用“前轻后重、逐级缩量”的多级漏斗流水线，尽早在前段用廉价算子筛除显性垃圾，仅让少量候选进入后段昂贵的全局去重与模型精筛，全链路留存率演进如下图所示。

![从原始多源网页归档到高信噪比预训练语料的五级漏斗清洗流水线与累计留存率演进。流水线遵循算子单价由低到高的排列顺序，依次经 DOM 树文本标签密度正文抽取并保护公式代码格式、URL 黑名单与 fastText 亚词特征语种识别、Gopher 与 FineWeb 启发式统计阈值筛查、全局精确加近似去重与评测集去污染及 PII 脱敏，最后经轻量语言模型困惑度分桶与多源二分类器精筛，最终往往仅保留原始抓取字节的百分之二点五至百分之三点五。](fig/cleaning_funnel.svg){width=95%}

漏斗第一级是文档对象模型（Document Object Model，简称 DOM）树正文抽取与格式保护。解析器（代表工具为 `Trafilatura`、`JusText` 与 `Resiliparse`）将 HTML 还原为树状 DOM 节点，在每个块级子树（如 `<article>`、`<div>`、`<p>`）上联合核算文本标签密度（子树内可见文字字节数与 HTML 标签字节数之比）和超链接文本密度（`<a>` 锚点内文字占该块总文字比例）。导航菜单与页脚友情链接标签嵌套稠密且超链接密度接近 `1.0`，而正文段落标签极少、句长充沛且链接稀疏；抽取器据此为块节点赋初值，再结合相邻兄弟节点上下文平滑救回夹在长段落间的短小章节标题。遍历 DOM 树时还须挂载专项保护规则，遇到 `<pre>` 与 `<code>` 节点时完整保留换行与空白缩进并转为 Markdown 围栏代码块，遇到 MathJax、KaTeX 或 MathML 节点时提取底层 `LaTeX` 公式文本，仅此一步即可剥离逾六成的 HTML 外壳与样板噪声。

漏斗第二级是统一资源定位符（Uniform Resource Locator，简称 URL）黑名单拦截与高吞吐语种识别（Language Identification，简称 LID）。URL 过滤器对照百万级域名黑名单直接丢弃成人、赌博、钓鱼木马站点，编码修复器同步纠正损坏的 UTF-8 字符。随后的语种识别需要在通用 CPU 上以每秒数万篇的吞吐为文档标注语种及置信度。工业界广泛采用 `fastText` 浅层线性分类器，它将文本切分为词与长度 `2` 至 `5` 的字符级亚词（Subword）$n$-gram，经哈希映射到固定查表嵌入矩阵并对整篇文档求均值池化，最后仅经一层线性分类头输出 `176` 种语言的后验概率。亚词特征对拼写变体高度鲁棒，且前向计算仅含查表加法与一次小矩阵向量乘，单核每秒即可分类逾万篇网页；系统通常仅保留目标语种置信度超过阈值（如 `0.65`）的文档并按语种物理分桶。

漏斗第三级是低成本启发式统计规则过滤（Heuristic Rule Filtering），代表规则集源于 DeepMind Gopher、Google C4 与 FineWeb 体系[^832-penedo-fineweb-2024]。启发式规则在单趟线性扫描中检验四组统计阈值。第一是长度与词形区间，剔除过短残片（低于 `50` 词）、超长机器转储日志（逾十万词）及平均词长异常的文档。第二是句法完整度，统计以合法句末标点结尾的行占比以拦截全无标点的导航词表（FineWeb 消融表明按整篇标点行比例温和卡控优于 C4 逐行硬删，可避免误删小标题与代码行）。第三是停用词覆盖度，检查是否包含若干高频功能词（Stopwords，如“的”“在”或 `"the"`、`"to"`）以筛除商品型号清单。第四是内部重复度与异常符号密度，一旦单篇内重复出现的行或段落字符占比超过阈值（如 `30%`），或异常非字母数字符号占比超标，即予淘汰，如下方取自 `code/pretrain_data_pipeline.py` 的代码所示。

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

经过启发式规则与全局去重后，漏斗末端引入基于模型的质量过滤（Model-Based Quality Filtering）剔除表面合规却语义空洞的软文。第一条路线是 CCNet 确立的语言模型困惑度（Perplexity，简称 PPL）分桶。给定在高质量参考语料上训练的语言模型 $P_\theta$，词元序列 $x_{1:T}$ 的困惑度定义为平均负对数似然的指数

$$\text{PPL}(x_{1:T}) = \exp\left(-\frac{1}{T}\sum_{t=1}^{T} \ln P_\theta(x_t \mid x_{<t})\right)$$

困惑度度量了参考模型对该文本感到的意外程度，工程上常采用 CPU 高速 $5$-gram 统计模型 `KenLM` 评估并执行头、中、尾三分桶。极低困惑度区间多为死循环重复日志或固定免责模板，极高困惑度尾部对应乱码与关键词拼凑垃圾，流畅高信息正文主要集中在中等偏低分桶。第二条路线是在 DataComp-LM（简称 DCLM）[^832-li-dclm-2024]与 FineWeb-Edu 中表现突出的有监督二分类质量打分器，以精选问答、教材或大模型按教学深度标注的样本为正类、随机原始网页为负类，训练轻量分类器输出质量得分。此处必须警惕单一参考分布造成的多样性偏差。若仅将维基百科词条奉为唯一正样本并激进截断，分类器会高度偏爱客观第三人称百科文风，将真实日常口语对话、地方方言、文学小说叙事及包含试错草稿的技术排错讨论统统打低分误杀，损害下游对话自然度与创作广度。现代流水线因而采用覆盖百科、文学、真实对话、代码讨论与数理推导的多元种子正样本，配合分桶分层抽样兼顾信噪比与分布多样性。

## 去重、污染检测与安全过滤

未经跨快照去重的互联网网页池中，逾半数词元属于精确或近似重复副本（如门户新闻转载、千万代码文件共享的开源协议头以及跨月重复抓取的静态页）。放任大规模重复文本进入训练会造成三重系统危害[^832-lee-dedup-2022]。第一是浪费宝贵训练算力与词元预算，强迫千卡集群在高频模板上反复更新梯度而挤占长尾知识学习。第二是诱发逐字背诵（Verbatim Memorization）与生成复读退化，加剧第 9.1.10 节的训练数据提取与隐私泄露风险；定量实验证实，一段数十词元的文本在语料中重复十次至百次以上时，模型受前缀触发一字不差背诵出原文（含夹带的私人地址或未公开源码）的概率呈超线性激增。第三是导致开发指标失真，随机切分的留出验证集与训练集高度重叠会使验证困惑度虚低，掩盖真实泛化差距。

工业界通过精确去重与近似去重两类互补算法消除多粒度冗余。精确去重在整篇与行段级对归一化文本计算 `SHA-256` 或 `xxHash128` 摘要保留首份副本；针对嵌在不同网页内部、未对齐换行边界的长共享模板，Katherine Lee 等提出基于后缀数组（Suffix Array）的跨文档精确子串去重[^832-lee-dedup-2022]。将全语料拼接为总长 $L$ 的字节序列 $T[0..L-1]$，后缀数组 $\text{SA}[0..L-1]$ 将全部起始位置的后缀按字典序升序排列。任何出现至少两次、长度不低于阈值 $L_{\min}$（常取 `50` 个词元）的精确重复子串，在排序后必然表现为相邻后缀 $\text{SA}[k-1]$ 与 $\text{SA}[k]$ 的公共前缀；因此只需线性时间建立最长公共前缀（Longest Common Prefix，简称 LCP）数组并单趟扫描所有 $\text{LCP}[k] \ge L_{\min}$ 的相邻位置，即可在 $O(L)$ 时间内定位并挖除全语料任意偏移处的精确长重复片段（内存受限时亦可结合 Rabin-Karp 多项式滚动哈希做定长窗口分布式碰撞）。

面对改动导语、重排个别句子、插入不同时间戳或附带不同评论区的整篇近似改写网页，精确匹配便不再奏效，需采用最小哈希加局部敏感哈希（MinHash + Locality-Sensitive Hashing，简称 MinHash-LSH）近似文档去重[^832-broder-minhash-1997]，其转化链路与概率特性如下图所示。

![MinHash 签名提取、条带化 LSH 哈希分桶碰撞与并查集连通分量裁剪流程及 S 形候选触发概率曲线。左栏展示将文档转化为定长 n-gram 集合后提取 K = b * r 维最小哈希签名，划分为 b 个条带（每带 r 行），任一条带 r 行完全一致即散列至同一桶产出候选相似对，再经并查集求取连通分量保留首篇代表元；右栏精确绘制不同 (b, r) 参数组合下的候选触发概率曲线 P_cand(s) = 1 - (1 - s^r)^b，对比无条带基准对角线 P = s 与近似阶跃拐点阈值。](fig/minhash_lsh_scurve.svg){width=95%}

算法首先将归一化后的文档 $A$ 按滑动窗口切分为定长词级或字符级 $n$-gram 集合（又称 Shingle 集）$S(A)$，以两集合交集与并集元素个数之比定义杰卡德相似度（Jaccard Similarity）

$$s = \text{Jaccard}(A, B) = \frac{|S(A) \cap S(B)|}{|S(A) \cup S(B)|} \in [0, 1]$$

在百亿篇文档（$N = 10^{10}$）上直接做两两集合求交需 $\binom{N}{2} \approx 5 \times 10^{19}$ 次运算，计算上绝无可能。MinHash-LSH 分两步将平方级比对化归为线性哈希扫描。第一步是最小哈希（MinHash）无偏降维。设在全语料所有 $n$-gram 全集 $\mathcal{U}$ 上均匀随机抽取一个排列置换 $\pi$，定义文档 $A$ 的最小哈希值为 $m_\pi(A) = \min_{x \in S(A)} \pi(x)$。分析并集 $S(A) \cup S(B)$ 中的全部元素，由于 $\pi$ 完全均匀随机，并集中每个元素成为整个并集最小元 $x^* = \arg\min_{x \in S(A) \cup S(B)} \pi(x)$ 的概率严格相等，皆为 $1 / |S(A) \cup S(B)|$。若 $x^*$ 落在任一侧差集内，两文档取到的最小值必然一高一低；唯独当且仅当全并集最小元 $x^*$ 恰好属于交集 $S(A) \cap S(B)$ 时，两文档才会共同取到 $\pi(x^*)$ 而令 $m_\pi(A) = m_\pi(B)$。因交集内共有 $|S(A) \cap S(B)|$ 个互不相交的等概候选，遂严格证得最小哈希无偏碰撞定理

$$\Pr[m_\pi(A) = m_\pi(B)] = \frac{|S(A) \cap S(B)|}{|S(A) \cup S(B)|} = \text{Jaccard}(A, B) = s$$

工程上利用大梅森素数域 $P = 2^{61} - 1$ 上的 $K$ 组独立线性同余哈希函数 $h_k(h) = (a_k h + c_k) \bmod P$ 逼近随机置换，即可把任意长度文档压缩为固定 $K$ 维整数签名向量。

第二步变换是条带化局部敏感哈希（Banded LSH）。将长度为 $K = b \times r$ 的签名均分为 $b$ 个互不重叠的条带（Band），每个条带含连续 $r$ 行（Row）签名值。把每个条带的 $r$ 元组作为复合键散列分桶，约定只要两篇文档在至少一个条带内的 $r$ 行签名完全一致（落入同一哈希桶），即提取为候选相似对。由各行置换相互独立且单行相等概率为 $s$ 可知，单个条带内 $r$ 行全部相等的概率为 $s^r$，该条带至少有一行不同的概率为 $1 - s^r$；全部 $b$ 个独立条带无一完整碰撞的概率即为 $(1 - s^r)^b$。取对立事件，两篇文档至少在一个条带发生碰撞成为候选对的精确概率为

$$P_{\text{cand}}(s) = 1 - (1 - s^r)^b$$

如前图右栏所示，行内与运算（指数 $r$ 压制低相似区误碰）和带间或运算（指数 $b$ 拉升近重复区召回）共同把平缓直线 $P = s$ 塑造成陡峭的 S 形阶跃曲线。利用小量近似 $(1 - s^r)^b \approx \exp(-b \cdot s^r)$，令指数项 $b \cdot s^r = 1$（此时触发概率达 $1 - e^{-1} \approx 0.632$），即解得阶跃拐点阈值 $\tau \approx (1/b)^{1/r}$。收集全部碰撞候选边后，系统借助路径压缩并查集（Union-Find）或分布式连通分量算法将相连文档合并为重复簇，每簇仅保留首篇或最高质量代表元，如下方取自 `code/pretrain_data_pipeline.py` 的代码所示。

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

此处选取十亿篇（$N = 10^9$）网页采用总签名维度 $K = 100$（划分为 $b = 20$ 个条带、每带 $r = 5$ 行，每条带折叠为 `8 B` 桶键）执行 MinHash-LSH 去重的空间占用与概率分离度核算作为示例。之所以选择该文档规模与 $(b=20, r=5)$ 参数组合，是因为十亿篇对应多快照单语种网页池的典型体量，而 $(20, 5)$ 则是开源清洗框架兼顾低假阳性与改写高召回的经典配置。十亿篇文档的 `20` 个条带桶键仅占 $10^9 \times 20 \times 8\ \text{B} = 1.6 \times 10^{11}\ \text{B} \approx 149.01\ \text{GiB}$，数十台 CPU 主机内存即可全量吞吐。其拐点阈值为 $\tau \approx (1/20)^{1/5} \approx 0.549$；对于真实相似度 $s = 0.20$ 的异主题文档，误碰概率低至 $P_{\text{cand}}(0.20) = 1 - (1 - 0.20^5)^{20} \approx 0.00638$（低于 `0.64%`）；在拐点 $s = 0.55$ 处跃升至 `0.642`；而对仅改动导语页脚、相似度 $s = 0.85$ 的近似改写网页，召回率高达 $P_{\text{cand}}(0.85) = 1 - (1 - 0.85^5)^{20} \approx 0.99999$。若需如 FineWeb 单快照去重那样仅剔除极高重合副本（$\tau \approx 0.84$），只需改取 $b = 9, r = 13$（$K = 117$）即可将拐点精确右移。

除通用去重外，语料入口还须建立严密的基准评测集去污染（Benchmark Decontamination）与隐私安全过滤防线，整体架构如下图所示。

![基准评测集去污染双层防线与个人身份信息占位脱敏及有害内容安全过滤架构。上半部展示待检语料流先后经过归一化高阶 13-gram 精确词串哈希碰撞检测与依托 8.3.1 向量近似最近邻索引的多语言语义嵌入相似度复核，剔除公开基准原题转载与跨语种翻译改写污染；下半部展示利用确定性有限自动机正则与高信息熵规则将邮箱、手机号与云私钥原地替换为语义占位符，并配合分级分类器清零违法与恶意攻击载荷。](fig/decontam_safety.svg){width=95%}

互联网技术博客、课程讲义与 GitHub 刷题库中遍布着 MMLU、GSM8K、HumanEval 等公开评测基准的原题和题解。一旦混入预训练语料，模型靠参数记忆即可跑出虚高榜单分数，直接报废第 8.3.4 节出口评测这把尺子。为此系统部署双层去污染防线。第一层是 GPT-3、PaLM 与 Llama 确立的归一化高阶 $n$-gram 精确重叠拦截，将评测题库剥离大小写与标点后建立 `13-gram` 连续词块内存哈希表（见 `code/pretrain_data_pipeline.py` 中的 `NgramDecontaminator`）；`13-gram` 既规避了短词组对日常用语的误杀，又能零遗漏捕获原题转载，命中后整篇丢弃或挖除前后各数百词元的上下文窗口。第二层面向“英文原题被翻译成中文或替换变量名与句式”的隐蔽跨译文改写污染，依托多语言双编码器与第 8.3.1 节向量近似最近邻索引检索高余弦相似度段落，再经交叉比对精准清除语义等价泄露。

在隐私与安全合规侧（衔接第 9.1.10 节），流水线利用确定性有限自动机（Deterministic Finite Automaton，简称 DFA）高速正则、高香农信息熵检测与轻量命名实体识别（Named Entity Recognition，简称 NER）扫描个人身份信息（Personally Identifiable Information，简称 PII），涵盖电子邮箱、手机号码、身份证号、IPv4 地址及误提交的云平台访问私钥（如 `sk-...`、`AKIA...`）。处置上普遍采用 `<EMAIL>`、`<PHONE>`、`<SECRET_KEY>` 语义占位符原地替换（见下方 `code/pretrain_data_pipeline.py` 中的 `scrub_pii`），相比整篇丢弃，原地替换既彻底抹除了隐私凭证，又避免误删头部带维护者邮箱的高价值开源代码与运维文档。针对有害与恶意内容则执行分级拦截，用权威黑名单与感知哈希零容忍清零违法侵害与暴恐材料，用专门分类器拦截勒索软件载荷与制毒配方，同时保留网络安全防御学术论文以维系模型的正当安全辨识基准。

```python
def scrub_pii(text: str) -> tuple[str, int]:
    """用语义占位符原地替换邮箱、电话号码与云密钥凭证，保留上下文语法结构。"""
    out, n1 = _EMAIL_RE.subn("<EMAIL>", text)
    out, n2 = _PHONE_RE.subn("<PHONE>", out)
    out, n3 = _SECRET_RE.subn("<SECRET_KEY>", out)
    return out, n1 + n2 + n3
```

## 数据配比与大规模处理流水线

各数据源清洗完毕后，形成体量悬殊的干净领域池，其中通用网页可达十万亿词元，开源代码约千亿至万亿词元，数学与科学论文及百科书籍仅数百亿至千亿词元。若按自然存量比例抽样，通用网页将垄断九成以上训练步数。数据配比（Data Mixing）即为 $M$ 个领域选定归一化混合权重 $\boldsymbol{\alpha} = (\alpha_1, \dots, \alpha_M)$（$\sum_{i=1}^M \alpha_i = 1$），控制训练批次从各领域采样的比例。

受控实验揭示不同领域间存在显著的跨领域正向迁移。将代码配比从自然存量的不足 `3%` 主动抬升至 `15%` 至 `25%`、将数学与学术文献抬升至 `8%` 至 `15%`，不仅提升编程与算术表现，还能大幅强化模型在通用自然语言多步逻辑推理、长程状态追踪与第 8.3.6 节智能体工具规划上的泛化表现，原因在于源码与形式化推导严苛的符号绑定和因果约束在参数层锤炼出了通用的多跳演绎回路。然而高价值稀缺领域不可无限制上调采样权重。在总训练预算 $D$ 固定时，提高独特词元存量仅为 $U_i$ 的稀缺领域权重意味着该领域文本将被多轮重复训练 $R_i = (\alpha_i D)/U_i$ 个轮次（Epochs）。Niklas Muennighoff 等确立的数据受限缩放定律（Data-Constrained Scaling Laws）[^832-muennighoff-dataconstrained-2023]证明，独特词元重复 $R$ 轮的边际信息增益随轮次呈指数衰减，其等效独特词元量满足

$$D_{\text{eff}}(U, R) \approx U + U \cdot R_D^* \left(1 - \exp\left(-\frac{R - 1}{R_D^*}\right)\right)$$

经验拟合中半衰常数 $R_D^* \approx 4$。当重复控制在 `4` 轮以内时，损失下降与等量全新数据几乎无异；一旦超过 `4` 轮继续强行高倍重复，等效数据量迅速渐近饱和于约 $5U$，边际收益趋零并诱发严重记忆过拟合，这也直接推动工业界转向第 8.3.3 节带验证器把关的合成数据工程以扩充独特词元基数 $U$。

在遵守重复轮次上限的前提下，数据配比寻优与底层 PB 级分布式处理系统的协同架构如下图所示。

![多源领域配比代理模型超额损失动态重加权闭环与 PB 级预训练数据处理系统的三阶段分布式执行架构。上半部展示先在多源干净领域池上运行小规模代理模型与参考模型，依据各领域超额损失按指数梯度自动上调高信息难学领域权重并在重复轮次上限约束下冻结最终配比；下半部展示承接 4.3.7 分布式计算引擎的三阶段物理流水线，依次为纯 CPU 密集零跨机通信的无状态流式算子融合、仅传紧凑桶键并治理超级热桶倾斜的全局 LSH 混洗去重，以及依托 8.3.1 Parquet 列式落盘、两级确定性打乱、BPE 预分词打包与全程数据血缘追踪的输出底座。](fig/mixture_distributed_pipeline.svg){width=95%}

为免在千亿目标模型上耗资试错，工程上借助一亿至十亿参数的小规模代理模型（Proxy Model）寻优。除在单纯形上采样多组权重拟合回归器的代理网格法（如 RegMix）外，更具代表性的自动化方法是以 DoReMi[^832-xie-doremi-2023] 为代表的领域超额损失动态重加权。若直接上调绝对损失 $\ell_{\text{proxy}, i}$ 最高的领域，优化器会被包含大量随机编号与口水废话、固有不可约香农熵极高的低质网页误导。DoReMi 先按基准配比训练同规模参考模型（Reference Model）测出各领域可学基线损失 $\ell_{\text{ref}, i}$ 以扣除固有不可约熵，再用代理模型超出参考基线的差值定义超额损失 $e_i = \max(0, \ell_{\text{proxy}, i} - \ell_{\text{ref}, i})$，通过乘性指数梯度上升与均匀下界平滑 $\epsilon$ 自动向“蕴含丰富可学规律却尚未学透”的代码、数学等高超额损失领域倾斜权重，如下方取自 `code/pretrain_data_pipeline.py` 的代码所示。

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

在系统工程落地层，数百 TB 语料流水线依托第 4.3.7 节 Apache Spark、Ray Data 或专用流式库 Datatrove，运行在数万核 CPU 主机集群与云对象存储之上，并按硬件瓶颈切分为三个物理阶段（见前图下半部）。第一阶段无状态流式解析与过滤覆盖 `WARC` 解压、DOM 抽取、`fastText` 语种识别、启发式规则、PII 脱敏、轻量打分及签名提取；因单篇判定彼此独立，属纯粹窄依赖，引擎实施进程内深度算子融合并以共享内存复用只读分类器权重，全程零中间落盘、零跨机通信，吞吐随 CPU 核数线性扩展。

第二阶段全局 LSH 混洗去重属宽依赖全对全混洗，瓶颈转为跨机架网络与归约内存，须严守两条工程铁律。其一是索引与正文分离传输，映射端仅向网络发送二十余字节的紧凑键对 `(band_id, band_hash) -> doc_id`，较原文缩减百倍以上通信量，归约端算出待删 `doc_id` 黑名单后再回源流式过滤原分片。其二是超级热桶倾斜治理，全网数百万张一模一样的默认报错页或空白模板页会碰撞进同一归约节点的单个超级热桶，若在内存缓存全桶列表做两两连边必触发单机内存溢出；由于同桶文档在连通分量下等价，映射端先用本地预归约（Combiner）合并同桶项，归约端仅驻留桶内首个最小代表元 `min_doc_id`，后续流经文档即刻输出星形边 `(min_doc_id, doc_id)` 随后释放，将任意千万级热桶的内存占用严格封顶在 $O(1)$。

第三阶段执行列式存储、确定性打乱、预分词打包与数据血缘登记。干净文档连同源 URL、快照号、语种与质量得分按第 8.3.1 节 Apache Parquet（或 Apache Arrow）列式压缩分片持久化，后续调整质量阈值或重配比时仅需秒级扫描几吉字节的元数据列而免于解压数十 TB 正文。交付第 8.1 节训练集群前，系统执行文件分片随机交错加进程内数吉字节滑动内存缓冲区的两级确定性全局随机打乱（Deterministic Shuffling），既彻底打散同站点局部相关性以稳定随机梯度下降收敛，又凭固定随机种子保障故障断点续训精确可复现；随后调用字节对编码（Byte-Pair Encoding，简称 BPE）离线预分词，以 `<EOS>` 拼接打包为平坦定长 `uint16/uint32` 二进制块供 GPU 训练节点经操作系统 `mmap` 零拷贝读取。最后，全程数据血缘（Data Lineage）底座为每个输出分片持久化输入快照号、算子代码哈希、模型打分器版本与随机种子账本，确保训练中途突发损失尖峰（Loss Spike）或遭遇版权合规问询时可在分钟级精准逆向溯源。下表汇总了流水线各阶段的资源特征与治理机制。

| 流水线阶段 | 核心算法与数据结构 | 主导硬件资源特征 | 典型系统风险与工程治理机制 |
|---|---|---|---|
| 正文抽取与语种识别 | DOM 文本标签比抽取、`fastText` 亚词分类 | 纯 CPU 计算密集，窄依赖零跨机通信 | 单进程算子融合免中间落盘，共享内存复用只读权重 |
| 启发式与模型质量过滤 | 重复行/标点/停用词阈值、`KenLM` 与二分类器 | CPU 计算为主，模型精筛需向量指令加速 | 前轻后重逐级缩量，多元正样本分桶防单一百科语体偏差 |
| 精确子串与近似文档去重 | 后缀数组 `LCP` 扫描、`MinHash-LSH` 加并查集 | 宽依赖全对全网络 `Shuffle` 与归约内存密集 | 仅混洗紧凑桶键与文档号，本地预归约加星形截断消解超级热桶 |
| 评测去污染与安全脱敏 | 归一化 `13-gram` 哈希、向量 `ANN`、`DFA` 正则 | 内存哈希查表与向量近邻检索混合负载 | 双层防线兼顾字面与跨译文改写，`<EMAIL>` 等占位符保代码语法 |
| 配比落盘、打乱与预分词 | `DoReMi` 超额损失重加权、`Parquet`、`BPE` 打包 | 顺序磁盘与对象存储 I/O 密集 | 列式裁剪支撑快速重配比，两级确定性打乱加 `mmap` 零拷贝供数 |

## 本节核心问题参考解答

对应开篇学习目标中的三组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于原始网页无法直接训练的原因、多级清洗漏斗分工以及模型质量打分的多样性偏差，原始网页归档逾八九成字节由 HTML 导航页脚样板、SEO 关键词堆砌农场、电商列表、编码乱码与重复镜像构成，且官方预提取的 `WET` 纯文本会毁掉代码块缩进与 `LaTeX` 公式结构。多级漏斗按“前轻后重”推进，先从 `WARC` 解析 DOM 树按文本标签比与链接密度抽取正文并保护公式代码格式；再经 URL 黑名单与 `fastText` 亚词线性分类器高速分流目标语种；接着用启发式统计规则（长度、句末标点比、停用词覆盖度、重复行与异常符号比）筛除显性机器垃圾；最后经 `KenLM` 困惑度三分桶与有监督二分类器做语义精筛。若仅将维基百科作为唯一正样本做激进截断，分类器会系统性误伤口语对话、方言、文学叙事与排错讨论草稿，须采用多领域种子正样本与分桶分层抽样守住语体多样性。

关于重复语料危害、MinHash-LSH 概率推导以及去污染与 PII 脱敏权衡，大规模重复会浪费训练算力、诱发超线性攀升的逐字背诵与隐私泄露，并因训练验证重叠导致验证困惑度虚低失真。后缀数组配 `LCP` 线性扫描可精准切除跨文档任意位置的长重复子串；近似改写文档则由 MinHash-LSH 处理。在均匀随机置换 $\pi$ 下，并集 $S(A) \cup S(B)$ 中每个元素成为全并集最小元的概率均等，当且仅当该最小元落在交集 $S(A) \cap S(B)$ 内时两文档最小哈希值相等，故 $\Pr[m_\pi(A) = m_\pi(B)] = |S(A) \cap S(B)| / |S(A) \cup S(B)| = s$。将 $K = b r$ 维签名分为 $b$ 带、每带 $r$ 行，单带 $r$ 行全同概率为 $s^r$，单带不全同概率为 $1 - s^r$，$b$ 带独立均未碰撞概率为 $(1 - s^r)^b$，至少一带碰撞的触发概率即为 $P_{\text{cand}}(s) = 1 - (1 - s^r)^b$，阶跃拐点满足 $\tau \approx (1/b)^{1/r}$，候选边再经并查集求连通分量保留单篇代表元。评测去污染结合归一化 `13-gram` 精确碰撞与第 8.3.1 节多语言向量近邻检索，同时拦截原题转载与跨译文改写以守卫第 8.3.4 节评测尺子。PII 脱敏用 `<EMAIL>`、`<PHONE>`、`<SECRET_KEY>` 原地占位替换，可在清除隐私凭证的同时避免整篇误删带维护者邮箱的优质开源代码。

关于数据受限缩放律、超额损失动态配比以及 PB 级三阶段分布式流水线特征，代码与数学语料的高结构约束可向自然语言多步逻辑推理产生正向迁移，但据数据受限缩放定律，稀缺独特词元多轮重复的边际增益呈指数衰减，超过约 `4` 轮后收益渐近饱和并诱发过拟合。DoReMi 先用参考模型测出各领域基线损失以扣除不可约固有熵，再按代理模型超额损失 $e_i = \max(0, \ell_{\text{proxy}, i} - \ell_{\text{ref}, i})$ 做指数梯度更新上调难学高信息领域权重。在 PB 级分布式执行上，阶段一无状态解析过滤属窄依赖纯 CPU 密集负载，借进程内算子融合实现零中间落盘与零跨机通信；阶段二全局 LSH 去重属宽依赖网络混洗与内存密集负载，仅传紧凑桶键与文档号并用本地预归约加首代表元星形截断将千万级超级热桶内存压至 $O(1)$；阶段三属顺序 I/O 密集负载，以 Parquet 列式压缩保留元数据支撑秒级重切片，经两级确定性打乱与 BPE 预分词连续打包供训练端 `mmap` 零拷贝读取，并全程登记数据血缘支撑秒级审计溯源。

## 参考来源

- 斯坦福大学 CS336《Language Modeling from Scratch》（Percy Liang 与 Tatsunori Hashimoto 主讲，2024 年春）第 13 至第 15 讲，网页正文抽取、语种识别、质量分类器、MinHash-LSH 大规模去重、基准去污染与领域配比系统实践
- Jure Leskovec、Anand Rajaraman 与 Jeffrey D. Ullman，《Mining of Massive Datasets》（第 3 版，Cambridge University Press，2020 年）第 3 章《Finding Similar Items》，k-Shingles、杰卡德相似度、最小哈希无偏碰撞定理与条带化 LSH 的 S 形曲线推导
- Andrei Z. Broder，On the Resemblance and Containment of Documents，《IEEE Compression and Complexity of Sequences 1997》，网页近似重复度量与最小哈希签名奠基论文
- Jack W. Rae 等，Scaling Language Models, Methods, Analysis & Insights from Training Gopher，《arXiv 2112.11446》，2021 年（及 Colin Raffel 等《Exploring the Limits of Transfer Learning with a Unified Text-to-Text Transformer》，《JMLR 2020》），Gopher 与 C4 启发式网页质量过滤规则体系
- Katherine Lee、Daphne Ippolito、Andrew Nystrom、Chiyuan Zhang、Douglas Eck、Chris Callison-Burch 与 Nicholas Carlini，Deduplicating Training Data Makes Language Models Better，《ACL 2022》，后缀数组精确子串去重、MinHash 近似去重及重复语料诱发逐字背诵的定量研究
- Guillaume Penedo 等，The FineWeb Datasets, Decanting the Web for the Finest Text Data at Scale，《NeurIPS 2024 Datasets and Benchmarks Track》，十五万亿词元级网页抽取、启发式消融、单快照独立去重与 Datatrove 分布式流水线架构
- Jeffrey Li 等，DataComp-LM, In Search of the Next Generation of Training Sets for Language Models，《NeurIPS 2024 Datasets and Benchmarks Track》，受控算力下模型质量过滤分类器与去重配比的大规模对照基准
- Niklas Muennighoff、Alexander M. Rush、Boaz Barak、Teven Le Scao 等，Scaling Data-Constrained Language Models，《NeurIPS 2023》，独特词元受限与多轮重复采样下边际收益衰减的缩放定律
- Sang Michael Xie 等，DoReMi, Optimizing Data Mixtures Speeds Up Language Model Pretraining，《NeurIPS 2023》，基于小型参考模型与代理模型领域超额损失的动态数据配比重加权算法

[^832-broder-minhash-1997]: Andrei Z. Broder 于 1997 年在《Proceedings of Compression and Complexity of Sequences》发表《On the Resemblance and Containment of Documents》，首次提出将网页转化为连续词块（Shingles）集合并用随机置换最小元素把集合杰卡德相似度无偏转化为定长签名相等概率，奠定了互联网规模近似去重的算法基石。

[^832-lee-dedup-2022]: Katherine Lee 等在 2022 年《ACL》发表《Deduplicating Training Data Makes Language Models Better》，系统证明了公开预训练语料中的大规模重复会浪费训练步数、虚增验证集指标并使模型逐字背诵训练样本的概率激增十倍以上，同时开源了可扩展的后缀数组精确子串去重与 MinHash-LSH 近似去重方案。

[^832-penedo-fineweb-2024]: Guillaume Penedo 等在 2024 年《NeurIPS》发表《The FineWeb Datasets, Decanting the Web for the Finest Text Data at Scale》，基于近百个 Common Crawl 历史快照从原始 `WARC` 重新提炼了 `15` 万亿词元开源语料及配套分布式框架 Datatrove，系统披露了各级抽取、启发式过滤与去重的留存率及消融增益。

[^832-li-dclm-2024]: Jeffrey Li 等在 2024 年《NeurIPS》发表《DataComp-LM, In Search of the Next Generation of Training Sets for Language Models》，在固定模型架构与训练浮点预算下对数百种清洗、去重与模型打分策略做了严格控制变量评测，证实多源高质量正样本训练的轻量 `fastText` 质量二分类器对下游推理表现具有关键贡献。

[^832-muennighoff-dataconstrained-2023]: Niklas Muennighoff 等在 2023 年《NeurIPS》发表《Scaling Data-Constrained Language Models》，将经典 Chinchilla 计算最优缩放定律推广至独特词元存量受限的多轮重复训练场景，定量揭示了重复采样在约 `4` 轮以内几乎无损、超过 `4` 轮后边际信息增益呈指数衰减趋零的普遍规律。

[^832-xie-doremi-2023]: Sang Michael Xie 等在 2023 年《NeurIPS》发表《DoReMi, Optimizing Data Mixtures Speeds Up Language Model Pretraining》，提出利用小型参考模型扣除各领域固有不可约熵，再由同规模代理模型按领域超额损失做极小极大指数梯度重加权，以极低试训成本为目标大模型搜索高效领域配比。
