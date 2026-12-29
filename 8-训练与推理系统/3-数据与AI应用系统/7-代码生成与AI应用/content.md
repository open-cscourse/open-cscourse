# 代码生成与AI应用

程序源代码与日常自然语言在表面上同为离散字符序列，底层系统约束却截然不同。自然语言具备高度的局部容错弹性，漏掉一个助词或替换近义词几乎不会妨碍理解段落大意；编程语言则受严格的形式语法与类型契约支配，少写半个闭合括号、拼错枚举字段名或是违背远端基础类的返回值类型契约，都会导致编译失败或运行时崩溃。单纯从左到右逐词续写的语言模型既无法感知编辑器光标下方已有的返回语句约束，也无法直接装下百万行工业代码仓库的跨模块符号依赖关系。进一步把智能模型嵌入日均承载千万次调用的企业生产服务乃至三维物理空间中的机器人本体时，孤立的张量推理引擎同样无法闭合工程链路，前者必须协同多租户词元限流网关、语义缓存、大小模型级联路由、并行安全护栏与线上隐式反馈飞轮，后者还必须在百赫兹硬实时力学制动包线内解耦高层语义规划与机载边缘伺服控制。从形式化代码生成、生产级大模型应用平台到具身智能与世界模型，现代人工智能应用系统的核心脉络均围绕高信噪比上下文提纯、分层推理调度与环境验证闭环展开。

## 光标双向感知与实时代码补全

面向开发者的代码生成（code generation）是大语言模型最早实现工业生产力转化的核心场景[^837-chen-codex-2021]。形式化程序语言相较自然语言具有两项本质差异。第一项差异是严格的上下文无关文法（context-free grammar）与跨文件符号依赖图（symbol dependency graph），如第 2.4.1 节所述，源码必须满足词法与语法生成式，且仓库内各模块通过导入与调用构成全局有向图，底层模块 `billing.py` 中参数签名的微小变更会立即令远端调用方契约断裂。第二项差异是代码天然拥有毫秒至秒级的确定性外部验证器（deterministic external verifiers），系统可在数毫秒内调用语法解析器与静态类型检查器（如 `mypy`、`tsc` 或 `rustc`）核验静态契约，并在数百毫秒内运行单元测试检验动态输入输出语义。这一廉价可复现的验证信号，既在离线阶段支撑了第 8.3.3 节合成轨迹筛选与第 8.1.9 节可验证奖励强化学习，也在在线推理期赋予了系统边生成、边实测、边自修的闭环能力。

在集成开发环境（integrated development environment，简称 IDE，集代码编辑、静态诊断与构建调试于一体的开发软件）中，高频交互形态是光标处的实时行间补全。传统自回归模型严格按从左到右顺序建模联合概率 $\prod_t P(x_t \mid x_{<t})$，而日常软件开发绝大多数编辑都发生在既有函数体中部。当光标停在函数中间某条 `return ` 之后时，光标上方的上文前缀定义了入参与局部变量，下方的下文后缀则规定了返回类型与括号闭合层级；仅输入上文会导致模型盲目续写，极易产生标识符冲突或语法未闭合的废代码。

Mohammad Bavarian 等提出的中间填充（fill-in-the-middle，简称 FIM，将光标前后的上文与下文重排至待生成片段之前以赋予单向自回归模型双向视野的训练与推理方法）[^837-bavarian-fim-2022]，在不改动单向因果注意力掩码的前提下化解了这一矛盾。训练数据流水线在源码中随机采样切分点，拆出上文前缀（Prefix）、中间待填段（Middle）与下文后缀（Suffix），引入专用控制哨兵重排为前缀-后缀-中间（prefix-suffix-middle，简称 PSM）序列

$$\texttt{<PRE>}\ \text{Prefix}\ \texttt{<SUF>}\ \text{Suffix}\ \texttt{<MID>}\ \text{Middle}\ \texttt{<EOT>}$$

或对调前两段构成后缀-前缀-中间（suffix-prefix-middle，简称 SPM）序列，正常计算下一词元交叉熵损失。推理期模型从 `<MID>` 开始自回归解码时，注意力视野已同时囊括上文作用域与下文闭合约束，直至输出 `<EOT>` 与下文无缝衔接。下面的 `build_fim_prompt` 函数给出了在线光标切分与 PSM 序列构造实现。

```python
def build_fim_prompt(source: str, cursor_offset: int, suffix_limit: int = 1024) -> str:
    """按前缀-后缀-中间（PSM）格式重排光标处上下文，供自回归模型感知首尾约束。"""
    prefix = source[:cursor_offset]
    suffix = source[cursor_offset : cursor_offset + suffix_limit]
    return f"<PRE>{prefix}<SUF>{suffix}<MID>"
```

除双向感知外，实时补全还受制于严苛的交互延迟服务等级目标（service level objective，简称 SLO，系统对响应延迟或可用性设定的量化达标门限）。程序员敲击键盘的自然思考停顿约为 150 至 300 ms，超过 300 ms 弹出的建议会打断键入节奏并导致采纳率骤降。为将数千词元上下文的补全延迟压入百毫秒内，生产后端需联调三项推理机制，整体流水线如下图所示。

![编辑器光标切分经 PSM 哨兵重排后，协同客户端防抖取消、增量前缀键值缓存与投机解码实现百毫秒级实时补全的流水线。](fig/fim_completion.svg){width=92%}

第一项是客户端防抖（debouncing）与过期请求抢占取消，插件在键盘停顿 50 至 75 ms 后才发请求，一旦用户继续敲入不匹配的新字符，网关立即通知第 8.2.5 节调度器中止旧请求并释放显存块。第二项是第 8.2.2 节分页前缀键值缓存的跨键入增量复用，复用未改动的上文或固定后缀物理块。第三项是第 8.2.3 节投机解码（speculative decoding，用轻量草稿器一次猜测多个候选词元并交由主模型单次前向并行核验的无损加速机制），源代码中的缩进、已声明长标识符与成对括号具有极高确定性，草稿单步接受率常达 $\alpha \approx 0.80\text{--}0.90$，单次主模型前向即可验证产出 4 至 5 个有效代码词元。

以携带 4096 个上下文词元、生成 24 个补全词元的典型单卡线上请求核算延迟账本，设专职代码模型单步解码耗时 $t_{\text{step}} = 8.0\ \text{ms}$，网络往返 20.0 ms。朴素部署需重算全部 4096 词元预填充（48.0 ms）并串行解码 24 步（192.0 ms），总延迟达 $48.0 + 192.0 + 20.0 = 260.0\ \text{ms}$，极易冲破 300 ms 红线。启用前缀键值缓存与窗口 $K = 5$ 的投机解码（每轮平均产出 4.0 个有效词元、单轮耗时 10.5 ms）后，前 3968 个上下文词元直接命中显存，仅需增量预填充新增的 128 个词元（3.5 ms），解码 6 轮耗时 $6 \times 10.5 = 63.0\ \text{ms}$，计入 20.0 ms 网络开销后总延迟降至 $86.5\ \text{ms}$，稳定落在百毫秒顺滑交互窗口之内。

## 仓库级语法骨架与沙箱自修复闭环

当任务升级为跨文件特性开发与缺陷修复时，系统进入仓库级软件工程智能体范畴。中型工业代码库动辄包含数千个源文件与数千万词元，远超单次窗口上限；若照搬自然语言固定字数滑动切块，又会粗暴劈断语法作用域，例如截出某成员方法体的同时切丢了文件顶部的跨模块导入与类属性类型注解，令模型无从判断被调用对象的合法接口。

高信噪比仓库级上下文工程将第 2.4.1 节抽象语法树（abstract syntax tree，简称 AST，将源代码按语法规则解析成的层次化树状结构表示）及语言服务器协议（language server protocol，简称 LSP，编辑器与静态分析后台查询符号定义和引用的标准化协议）同第 8.3.5 节混合检索相结合。系统一方面按完整类或顶层函数语法节点建立稀疏标识符与稠密向量双索引；另一方面解析跨文件导入与调用图，提取紧凑的 AST 类型签名骨架。对于焦点文件引用的关联模块，模型只需知晓类名、属性类型、方法参数与返回类型契约，无需阅读其内部冗长实现。遍历 AST 将无关函数体折叠为省略号 `...` 可省去 70% 至 85% 词元预算而零失真保留接口契约，对比效果如下图所示。

![基于跨文件 AST 符号引用排序并折叠函数实现体的类型签名骨架与朴素按字数全文拼接截断的词元效率对比。](fig/ast_repo_skeleton.svg){width=92%}

下面的 `extract_repo_ast_skeleton` 函数基于标准库 `ast` 提取焦点文件引用的外部符号，将关联类与函数压缩为类型签名桩代码，按引用命中分排序后在严格词元预算内择优组装。在包含 `billing.py`、`metrics.py` 与 `unrelated.py` 且预算限为 36 个词元的算例中，朴素全文截断被 `billing.py` 内部算术实现耗尽配额而漏掉 `format_cost`；AST 签名骨架则剔除未引用的 `UnusedAuditExporter`，仅用 23 个词元便集齐了 `QuotaLedger.deduct` 与 `format_cost` 全部被调用接口签名。

```python
def extract_repo_ast_skeleton(
    focal_code: str,
    repo_files: dict[str, str],
    token_budget: int,
) -> str:
    """按跨文件 AST 符号引用关系提取类型签名骨架，在严格词元预算内最大化接口覆盖度。"""
    needed = _referenced_symbols(focal_code)
    ranked_stubs: list[tuple[int, str, str]] = []
    for path in sorted(repo_files):
        tree = ast.parse(repo_files[path])
        for node in tree.body:
            if isinstance(node, (ast.ClassDef, ast.FunctionDef)):
                stub = _render_signature_stub(node)
                sub_names = {
                    sub.name
                    for sub in getattr(node, "body", [])
                    if isinstance(sub, ast.FunctionDef)
                }
                hit_score = (2 if node.name in needed else 0) + len(sub_names & needed)
                if hit_score > 0:
                    ranked_stubs.append((-hit_score, path, f"# file {path}\n{stub}"))
    ranked_stubs.sort()
    selected: list[str] = []
    used_tokens = 0
    for _, _, block in ranked_stubs:
        cost = len(block.split())
        if used_tokens + cost <= token_budget:
            selected.append(block)
            used_tokens += cost
    return "\n".join(selected)
```

在代码修改输出层，重写整份千行源文件既耗费数十秒解码带宽，又极易诱发模型擅自用省略注释删光原有代码或静默改错无关常量。生产级代码智能体普遍强制输出增量差异补丁，特别是舍弃脆弱数字行号的唯一锚点查找替换块（search-replace block），要求模型给出包含变更处上下数行原代码的查找块 `SEARCH` 与替换块 `REPLACE`。执行器落盘前校验 `SEARCH` 在原文件中的精确出现次数，0 次代表幻觉、大于 1 次代表锚点歧义，唯独精确匹配 1 次时才执行原子替换。

面对复杂边界条件，单次解码直出（$\text{Pass@}1$）仍难免出错。依托确定性验证器构建测试时执行引导自修复闭环，是真实开源缺陷基准 SWE-bench[^837-jimenez-swebench-2024] 上工程智能体提升解决率的核心机制，流程如下图所示。

![唯一锚点差异补丁精确校验后送入无网限额隔离沙箱运行编译与回归测试，并在失败时截取精简报错堆栈回注模型定向修复的闭环。](fig/sandbox_self_repair.svg){width=92%}

该闭环先构造触发故障的复现测试并生成候选补丁；随后依托第 4.1.13 节命名空间、控制组（control groups，简称 `cgroups`，Linux 内核限制进程组处理器时间与内存配额的资源隔离机制）及只读镜像叠加可写层拉起无外网瞬态隔离容器沙箱，防范未审代码死循环或破坏宿主机；若编译或单测失败，控制器截取报错行与精简堆栈回注上下文驱动定向自修（见下方核心循环），直至同时跑通新增复现用例与模块全量存量回归测试集，杜绝硬编码特定输入的投机补丁。三类代码生成系统形态的关键工程边界对比如下表。

```python
        try:
            patched = apply_search_replace_patch(original_code, search_blk, replace_blk)
            namespace: dict[str, object] = {}
            compiled = compile(patched, f"<sandbox_candidate_{idx}>", "exec")
            exec(compiled, namespace)
            fn = namespace[entry_fn]
            if not callable(fn):
                raise TypeError("entry_not_callable")
            for args, expected in test_cases:
                actual = fn(*args)
                if actual != expected:
                    raise AssertionError(f"args={args} expected={expected} got={actual}")
            history.append({"attempt": idx, "status": "passed", "error": ""})
            return {"accepted_code": patched, "attempts": idx, "history": history}
        except Exception as exc:
            history.append({"attempt": idx, "status": "failed", "error": type(exc).__name__})
```

| 代码系统形态 | 交互延迟目标 | 上下文组装核心机制 | 输出表示契约 | 外部验证与安全隔离边界 |
|---|---|---|---|---|
| 编辑器实时行间补全 | 端到端 80 至 200 ms | 光标切分 FIM 重排加近期打开标签页片段 | 数词元至数行纯代码续写 | 客户端语法树括号检查；增量前缀缓存加投机解码 |
| 对话式局部代码重构 | 首词元低于 1 s，整段数秒 | 用户选中代码块加当前文件 LSP 符号大纲 | 代码块或单文件查找替换块 | 编辑器即时静态语法与类型诊断高亮，人工审阅采纳 |
| 仓库级自主工程智能体 | 分钟级异步后台任务 | 跨文件 AST 签名骨架加混合检索与工具探测 | 多文件唯一锚点补丁集与单测 | 无网限额隔离容器沙箱；跑通复现单测加全量回归集 |

## 统一模型网关与多级级联路由

当企业大模型服务走向日均千万次请求的生产环境时，线上流量混杂着高频简单咨询与跨文档深度推理的悬殊复杂度，同时面临突发流量洪峰、单可用区掉线与算力成本压力。位于所有客户端与推理池之间的统一模型网关构成了平台的第一道流量治理中枢。

传统微服务网关常按每秒请求数（requests per second，简称 RPS，单位时间内放行的请求调用次数）限流；但在大模型负载下，50 词元的短分类请求与挂载 32000 词元长文档并解码 4000 词元的报告请求，在预填充算力与键值缓存显存占用时间上相差逾三个数量级。按请求条数限流会让单个提交批量长上下文的租户占满共享显存池，恶化其他租户的第 99 百分位尾延迟。生产级网关因此实施租户级词元令牌桶限流（见下方 `TokenBucketLimiter`），准入时按实测提示词元加预估最大输出词元预扣配额，结束后按实际生成量多退少补，并在主池连续超时时触发熔断切换灾备池。

```python
@dataclass
class TokenBucketLimiter:
    """租户级词元令牌桶限流器，按输入加最大输出预估词元数拦截突发流量洪峰。"""

    capacity: float
    refill_per_sec: float
    available: float
    last_ts: float = 0.0

    def allow_request(self, now_ts: float, prompt_tokens: int, max_new_tokens: int) -> bool:
        elapsed = max(0.0, now_ts - self.last_ts)
        self.available = min(self.capacity, self.available + elapsed * self.refill_per_sec)
        self.last_ts = now_ts
        cost = float(prompt_tokens + max_new_tokens)
        if self.available >= cost:
            self.available -= cost
            return True
        return False
```

完成准入限流后，削减推理总拥有成本（total cost of ownership，简称 TCO，涵盖硬件折旧、能耗与线上算力消耗的综合运营支出）与平均延迟的核心手段是语义缓存加大小模型级联路由[^837-frugalgpt-chen-2023]。针对企业流量的幂律重尾特征，网关设置三级分流漏斗，结构如下图所示。

![统一模型网关完成词元令牌桶准入后，依次经语义向量缓存、带低置信度自动回退的轻量小模型池与旗舰大模型池分流的三级级联架构。](fig/gateway_cascade.svg){width=92%}

第 1 级为基于第 8.3.1 节向量索引的语义向量缓存，对租户权限隔离域内的公共知识查询检索近似问答对，余弦相似度超阈值（如 0.92）时在 12 ms 内直接返回，GPU 推理消耗归零。第 2 级由基于偏好胜率数据训练的轻量路由器[^837-ong-routellm-2024]将低复杂度常规分类抽取分发至 7B 或 8B 轻量小模型池快速作答；网关实时监测小模型输出置信度，一旦低于安全阈值（如 0.80）便自动触发级联回退交旗舰大模型重答兜底。第 3 级旗舰大模型池挂载第 8.3.5 节检索增强生成（retrieval-augmented generation，简称 RAG，先从知识库检索相关证据块再拼入上下文联合生成的架构）与第 8.3.6 节工具链，专攻高难长尾推理。下面的 `evaluate_gateway_cascade` 核心分支给出了三级分流与并行护栏延迟重叠的核算实现。

```python
    for req in requests:
        if req.cache_similarity >= cache_thresh:
            cache_hits += 1
            total_ms += max(guardrail_ms, cache_ms)
            total_cost += cache_cost
            correct_cnt += 1 if req.large_correct else 0
        elif req.complexity <= easy_thresh:
            first_stage_ms = max(guardrail_ms, small_prefill_ms) + small_decode_ms
            if req.small_confidence >= conf_thresh:
                small_only += 1
                total_ms += first_stage_ms
                total_cost += small_cost
                correct_cnt += 1 if req.small_correct else 0
            else:
                large_calls += 1
                total_ms += first_stage_ms + large_prefill_ms + large_decode_ms
                total_cost += small_cost + large_cost
                correct_cnt += 1 if req.large_correct else 0
        else:
            large_calls += 1
            total_ms += max(guardrail_ms, large_prefill_ms) + large_decode_ms
            total_cost += large_cost
            correct_cnt += 1 if req.large_correct else 0
```

按企业平台典型流量画像核算，设 25% 命中语义缓存（12 ms，0.00005 美元）、50% 属简单任务交小模型（预填充 20 ms、解码 110 ms、0.00040 美元，其中 45% 高置信直出，5% 低置信回退旗舰模型救回）、25% 复杂任务直达旗舰模型（预填充 75 ms、解码 745 ms、0.00850 美元），并行输入护栏耗时 25 ms。三种方案对比如表所示。在日均 1000 万次请求规模下，三级级联将每日算力账单从 8.50 万美元压至 2.76 万美元，平均延迟从 820.0 ms 压至 319.8 ms，且借低置信回退无损维持了 98.0% 准确率。

| 路由架构方案 | 旗舰大模型承载比例 | 平均端到端响应延迟 | 每千次请求算力成本 | 端到端综合准确率 | 架构帕累托特征 |
|---|---|---|---|---|---|
| 全量调用旗舰大模型 | 100% | 820.0 ms | 8.50 美元 | 98.0% | 准确率最高，常规重复流量耗费高昂旗舰卡时 |
| 全量调用轻量小模型 | 0% | 135.0 ms | 0.40 美元 | 70.0% | 成本延迟极低，复杂推理与边界样本大量答错 |
| 语义缓存加级联路由 | 30%（含 5% 回退） | 319.8 ms | 2.76 美元 | 98.0% | 无损保持 98.0% 准确率，延迟降 61.0%，成本降 67.5% |

## 并行安全护栏与线上隐式数据飞轮

生产级平台还须在输入输出边界守住合规安全底线，并将线上交互转化为模型迭代燃料。若将深度安全模型串行置于主推理之前，会白白拉长首词元延迟；若仅靠用户点赞收集反馈，又会陷入样本极度稀疏的困境。现代平台通过异步并行安全护栏、流式审批交互与隐式留存率数据飞轮构建完整闭环，如下图所示。

![本地正则脱敏后将异步安全护栏同主模型投机预填充并发重叠以隐藏首词元检查延迟，并采集远期留存率驱动后训练的数据飞轮架构。](fig/parallel_guardrail_flywheel.svg){width=92%}

在安全防线侧（衔接第 9.1.10 节），网关先在毫秒内执行本地确定性正则扫描，将身份证号、手机号与密钥等敏感个人信息（personally identifiable information，简称 PII，可定位自然人或账户凭据的保密字段）替换为 `<PHONE_TOKEN_1>` 等可逆占位符；随后同时并发发出百兆安全分类护栏请求（检测越狱与外部检索间接提示注入，耗时 25 ms）与主模型投机预填充请求。流式门控仅等待 $\max(t_{\text{guard}}, t_{\text{prefill}})$，正常流量在主模型预填充完成时护栏早已放行，首词元零额外延迟即刻刷出；一旦判定违规，门控立即丢弃缓冲并通知底层调度器取消请求释放显存块。

在人机交互侧，平台采用服务端推送事件（server-sent events，简称 SSE，基于单条长连接由服务端持续单向推送增量帧的流式协议）渲染正文与工具阶段状态；用户点击停止生成时，断开信号直达连续批处理引擎在下一解码步立即回收物理键值块。对于群发通知、数据库更新删除或资金划拨等不可逆高危写操作，工作流强制插入人工审批检查点，将待执行参数持久化落盘并挂起协程，待授权人员显式批准签名后方真正触发外部写接口。

在可观测性与数据飞轮侧，全链路追踪记录每笔请求的检索得分、路由层级与延迟分解。由于用户主动点击赞踩的显式反馈覆盖率不足 1%，高水平应用转而无感采集隐式行为遥测。以智能研发与文档协作为例，平台在统计当场按键采纳的即时接受率之外，持续追踪更具真实质量区分度的远期留存率（persistence rate），即被采纳插入编辑器的生成代码或文本在 30 分钟后乃至最终版本库提交（`git commit`）时真正保留下来的字符比例。联合两项指标既能筛出“当场采纳却在十秒内被全盘删改”的典型盲区负例，又能捕获模型初稿与人类专家改对终稿之间的真实编辑差异对。脱敏验证后的高留存轨迹与人类编辑差异对定期回流第 8.3.3 节监督微调与直接偏好优化（direct preference optimization，简称 DPO，在优选与劣选成对回复上直接优化策略相对似然比的对齐算法）数据池以强化级联小模型，高频坏例同步沉淀入第 8.3.4 节黄金回归集，驱动分流比与生成质量持续攀升。

## 具身快慢双系统与潜空间世界模型

当智能体拥有物理传感器与执行器本体并进入三维物理空间闭环作业时，计算系统便迈入具身智能（embodied artificial intelligence，在真实三维物理环境中闭环感知与行动的物理智能系统）。物理环境连续、部分可观测且接触不可逆，一次碰撞即可损毁工件与机械臂。视觉-语言-动作模型（vision-language-action model，简称 VLA，将多视角图像、自然语言指令与本体状态直接映射为物理动作的多模态基座模型，如 RT-2[^837-brohan-rt2-2023]）把大规模图文基座的开放世界物理常识引入机器人控制，克服了传统封闭类别检测加手工状态机遇到新物体即失效的局限。

然而在系统工程上，数十亿参数的云端多模态大模型绝不能直接串行充当电机唯一伺服控制器。刚体接触与动态平衡受牛顿力学支配，要求底层回路达到 50 至 500 Hz（周期 2 至 20 ms）硬实时响应，而大模型单次推理加无线网络尾延迟抖动常达数百毫秒。现代具身系统普遍解耦为快慢双系统分层架构，其结构与制动安全包线对比如图所示。

![具身智能低频高层 VLA 慢系统与机载边缘 SoC 高频实时快系统分层架构，以及云端 2 Hz 直控同机载 200 Hz 回路的物理制动距离对比。](fig/embodied_dual_loop.svg){width=92%}

运行在 1 至 5 Hz 的慢系统由高层 VLA 负责开放语义理解、物体操作可供性识别与阶段性子目标拆解；运行在 50 至 500 Hz 的快系统则全量本地部署于第 3.6.6 节机载边缘异构片上系统（system-on-chip，简称 SoC，同片集成实时多核处理器与神经网络处理单元 NPU 的机载低功耗芯片），彻底隔绝外网抖动。快系统高频读取光电编码器、腕部力矩与惯性测量单元（inertial measurement unit，简称 IMU，高频测量机身三轴角速度与线加速度的姿态传感器），运行模型预测控制（model predictive control，简称 MPC，每周期向前滚动优化有限时域动作序列并仅执行首步动作的闭环控制方法）或扩散策略（diffusion policy）[^837-chi-diffusionpolicy-2023]。由于人类绕障示教常存在左绕与右绕多条合法轨迹，单高斯回归求期望平均会输出直撞障碍中央的错误动作，而扩散策略通过条件迭代去噪完整建模连续动作块的多模态分布，可在毫秒预算内采样平滑绕障动作。下面的 `check_dual_loop_safety_margin` 函数定量核算了控制频率与通信抖动对物理制动距离的约束。

```python
def check_dual_loop_safety_margin(
    obstacle_dist_m: float,
    speed_mps: float,
    loop_hz: float,
    comm_jitter_s: float,
    max_decel_mps2: float = 6.0,
) -> dict[str, float | bool]:
    """核算单个控制周期加通信抖动内的盲行距离与全力制动总停车距离是否超出物理避障边界。"""
    reaction_s = (1.0 / loop_hz) + comm_jitter_s
    blind_travel_m = speed_mps * reaction_s
    braking_m = (speed_mps * speed_mps) / (2.0 * max_decel_mps2)
    stop_dist_m = blind_travel_m + braking_m
    return {
        "reaction_s": reaction_s,
        "blind_travel_m": blind_travel_m,
        "stop_dist_m": stop_dist_m,
        "is_safe": stop_dist_m < obstacle_dist_m,
    }
```

设轮式具身机器人以 $v = 1.5\ \text{m/s}$ 移动，前方 $D_{\text{obs}} = 0.40\ \text{m}$ 突发障碍，最大制动减速度 $a_{\max} = 6.0\ \text{m/s}^2$，纯物理滑行制动距离恒为 $d_{\text{brake}} = v^2 / (2 a_{\max}) = 0.1875\ \text{m}$。若由 2 Hz（周期 0.50 s）且带 0.15 s 网络排队抖动的云端大模型串行直控，反应延迟达 $0.65\ \text{s}$，盲行距离 $1.5 \times 0.65 = 0.975\ \text{m}$，总停车距离达 $1.1625\ \text{m} \approx 1.163\ \text{m}$，严重突破 0.40 m 发生碰撞；改用机载 SoC 上的 200 Hz（周期 0.005 s，零外网抖动）实时回路后，盲行距离仅 $0.0075\ \text{m}$，总停车距离压至 $0.195\ \text{m} < 0.40\ \text{m}$，平稳刹停后再通知慢系统重规划绕行。

为突破真实机械臂一比一墙钟时间采样引发的物理交互数据稀缺，具身数据工程协同三条路径。其一是主从同构连杆或动作捕捉遥操作高精示教；其二是跨机器人本体数据池化共享（如整合二十余种机械构型逾百万条轨迹的 Open X-Embodiment[^837-openx-embodiment-2024]），在统一末端坐标系上联合预训练主干；其三是基于 GPU 大规模并行物理仿真的虚实迁移（simulation-to-real transfer，简称 Sim-to-Real，在高速仿真器训练策略再迁移至真实硬件的路径），借域随机化（domain randomization）[^837-tobin-domainrand-2017]在回合重置时随机扰动摩擦、负载质心、延迟与光照纹理，迫使策略习得跨越虚实分布差异的稳健控制律。

进一步让智能体从交互观测中自主学习环境内部因果预测模拟器，便是世界模型（world models）的核心追求。David Ha 与 Jürgen Schmidhuber 将其定义为预测下一状态与风险反馈的内部动力学模型 $\hat{s}_{t+1}, \hat{r}_{t+1} = \hat{f}_\psi(s_t, a_t)$[^837-ha-worldmodels-2018]，既可在离线想象轨迹上高样本效率训练策略（如 Dreamer 系列[^837-hafner-dreamerv3-2023]），又可在在线施力前并行开展多步反事实推演。围绕预测空间的选择，像素视频生成式路线与紧凑潜空间预测路线（如 Yann LeCun 提出的联合嵌入预测架构 joint-embedding predictive architecture，简称 JEPA，在抽象表征空间预测因果状态演化的架构[^837-lecun-jepa-2022]）的工程权衡对比如表所示。

| 对比维度 | 像素与视频空间生成式世界模型 | 紧凑潜空间预测世界模型（JEPA 与 Dreamer 类） |
|---|---|---|
| 状态预测空间 | 高维原始像素张量 $\hat{o}_{t+1} \in \mathbb{R}^{H \times W \times 3}$ | 低维紧凑物理语义潜向量 $\hat{z}_{t+1} = \hat{f}_\psi(z_t, a_t) \in \mathbb{R}^d$ |
| 单次推演计算开销 | 秒至十秒级加速卡算力，难入实时控制回路 | 微秒至毫秒级向量递推，单步可并行推演数百条轨迹 |
| 无关随机细节消耗 | 耗费大容量重构树叶晃动、地面反光等无关纹理 | 编码器滤除无关像素噪声，聚焦刚体位姿与接触不变量 |
| 主要工程适用场景 | 离线合成高保真视觉仿真与长尾场景可视化审阅 | 在线毫秒级反事实避障规划（配正则约束防表征坍塌） |

在线控制无需耗费巨量算力渲染背景无关纹理。紧凑潜空间世界模型先经编码器 $z_t = E_\phi(o_t)$ 压缩物理状态，再在潜空间高速递推多条候选动作轨迹并剪枝碰撞分支，闭环流程如下图所示。

![紧凑潜空间世界模型滤除无关像素纹理后并行递推多条候选动作轨迹、剪枝碰撞分支并滚动执行最优首步动作的反事实推演闭环。](fig/latent_world_model.svg){width=92%}

下面的 `WorldModelMPCPlanner.select_action` 方法演示了这一反事实规划机制。当起点 `(0.0, 0.0)` 与目标 `(1.0, 0.0)` 中央 `(0.5, 0.0)` 处存在半径 0.22 m 的危险区时，规划器在内部潜空间推演中提前检出贪心直线轨迹的 `max_risk > risk_limit` 并予以剪枝，零硬件损伤地选出侧向安全绕障首步动作 `(1.0, 1.2)`。

```python
    def select_action(
        self,
        init_state: tuple[float, float],
        candidate_sequences: list[list[tuple[float, float]]],
        risk_limit: float = 0.0,
    ) -> tuple[tuple[float, float], float]:
        """在内部世界模型中并行展开多条候选动作序列，剔除碰撞轨迹并返回最低代价首步动作。"""
        best_first_action = (0.0, 0.0)
        best_cost = float("inf")
        for seq in candidate_sequences:
            z = init_state
            max_risk = 0.0
            effort = 0.0
            for act in seq:
                z, risk = self.predict_next_latent(z, act)
                max_risk = max(max_risk, risk)
                effort += 0.02 * (act[0] * act[0] + act[1] * act[1])
            if max_risk > risk_limit:
                continue
            goal_dist = math.hypot(z[0] - self.goal[0], z[1] - self.goal[1])
            total_cost = goal_dist + effort
            if total_cost < best_cost:
                best_cost = total_cost
                best_first_action = seq[0]
        return best_first_action, best_cost
```

综观代码生成系统、企业大模型平台与具身智能系统，三者在底层架构上高度同构，均以跨文件 AST 骨架、权限隔离混合检索或仿真域随机化提纯高信噪比输入，以投机解码、语义缓存大小模型级联或快慢双系统实施分层推理，并以无网容器沙箱、并行护栏留存率飞轮或潜空间世界模型闭合验证回路。至此第 8 章训练与推理系统全栈闭环已完整贯通，下一章将转向横跨全书计算栈的系统安全、容错可靠性与软硬件协同专题。

## 参考来源

| 来源 | 文献或课程名称 | 核心技术贡献与对应内容 |
|---|---|---|
| Mark Chen 等 (2021) | Evaluating Large Language Models Trained on Code (*arXiv:2107.03374*) | 代码大模型 Codex 与基于隔离沙箱运行单元测试核算功能通过率的评测准则 |
| Mohammad Bavarian 等 (2022) | Efficient Training of Language Models to Fill in the Middle (*arXiv:2207.14255*) | 自回归模型中间填充（FIM）前缀-后缀-中间哨兵重排训练与光标双向补全范式 |
| Carlos E. Jimenez 等 (2024) | SWE-bench: Can Language Models Resolve Real-World GitHub Issues (*ICLR 2024*) | 真实开源仓库缺陷定位、增量差异补丁生成与容器沙箱全量回归测试基准 |
| Lingjiao Chen 等 (2024) / Isaac Ong 等 (2025) | FrugalGPT (*TMLR 2024*) 与 RouteLLM: Learning to Route LLMs with Preference Data (*ICLR 2025*) | 生产级语义缓存、偏好数据轻量路由器与大小模型级联降本增效架构 |
| Anthony Brohan 等 (2023) / Open X-Embodiment (2024) | RT-2 (*CoRL 2023*) 与 Open X-Embodiment (*ICRA 2024*) | 视觉-语言-动作（VLA）具身基座模型与跨机器人本体标准化共享数据集 |
| Cheng Chi 等 (2023) | Diffusion Policy: Visuomotor Policy Learning via Action Diffusion (*RSS 2023*) | 条件去噪扩散建模多模态连续机器人动作块的机载实时视觉运动策略 |
| Josh Tobin 等 (2017) | Domain Randomization for Transferring Deep Neural Networks from Simulation to the Real World (*IROS 2017*) | 物理仿真器力学与视觉参数域随机化跨越虚实分布差异的经典方法 |
| David Ha 与 Jürgen Schmidhuber (2018) / Danijar Hafner 等 (2023) | World Models (*NeurIPS 2018*) 与 Mastering Diverse Domains through World Models (*arXiv:2301.04104*) | 内部环境动力学预测世界模型与潜空间想象轨迹策略学习 |
| Yann LeCun (2022) | A Path Towards Autonomous Machine Intelligence (*OpenReview 技术报告*) | 联合嵌入预测架构（JEPA）紧凑表征空间世界模型与分层模型预测规划 |
| 斯坦福大学 CS329A / 加州大学伯克利分校 CS285 | *Self-Improving AI Agents* 与 *Deep Reinforcement Learning* 公开课程讲义 | 执行反馈引导测试时代码自修复、企业模型路由飞轮与世界模型控制规划 |

[^837-chen-codex-2021]: Mark Chen 等在 2021 年发表《Evaluating Large Language Models Trained on Code》，展示了代码大模型 Codex 的函数生成能力，并确立了依托隔离沙箱执行单元测试核算功能正确率（$\text{Pass@}k$）的确定性评测准则。

[^837-bavarian-fim-2022]: Mohammad Bavarian 等在 2022 年发表《Efficient Training of Language Models to Fill in the Middle》，证明将代码样本切分重排为 `<PRE>` 前缀 `<SUF>` 后缀 `<MID>` 中间段格式，可在保持单向自回归架构不变的前提下实现光标首尾双向感知补全。

[^837-jimenez-swebench-2024]: Carlos E. Jimenez 等在 2024 年《ICLR》发表仓库级软件工程基准 SWE-bench，以真实开源仓库故障工单与容器内复现及回归测试集推动了 AST 符号骨架检索与沙箱执行自修复架构演进。

[^837-frugalgpt-chen-2023]: Lingjiao Chen、Matei Zaharia 与 James Zou 提出大模型级联框架 FrugalGPT，通过语义缓存加按置信度逐级回退升级的模型级联流水线大幅降低推理算力成本与平均延迟。

[^837-ong-routellm-2024]: Isaac Ong 等提出基于偏好对比数据训练轻量路由器的 RouteLLM 框架，动态预测小模型与旗舰大模型的胜率差距以逼近延迟、成本与准确率帕累托前沿。

[^837-brohan-rt2-2023]: Anthony Brohan 等在 2023 年《CoRL》发表 RT-2，验证了将预训练视觉语言多模态模型与机器人动作轨迹联合微调可涌现出开放世界物体与常识指令泛化操控能力。

[^837-chi-diffusionpolicy-2023]: Cheng Chi 等在 2023 年《RSS》发表 Diffusion Policy，以连续动作块上的条件去噪扩散过程攻克了多模态人类示教下的传统单模态回归平均失真与控制抖动难题。

[^837-openx-embodiment-2024]: Open X-Embodiment 团队在 2024 年《ICRA》整合二十余种机械构型逾百万条真实物理操作轨迹，证实跨本体联合预训练可显著提升具身策略向新任务与新硬件的迁移效率。

[^837-tobin-domainrand-2017]: Josh Tobin 等在 2017 年《IROS》提出域随机化方法，通过在仿真器中大范围随机扰动光照纹理与动力学参数跨越仿真与真实硬件之间的分布差距。

[^837-ha-worldmodels-2018]: David Ha 与 Jürgen Schmidhuber 在 2018 年《NeurIPS》发表《World Models》，提出用编码器压缩高维观测并在紧凑潜空间预测状态演化以支撑内部虚拟推演学习。

[^837-hafner-dreamerv3-2023]: Danijar Hafner 等提出基于循环状态空间模型的通用世界模型强化学习算法 DreamerV3，依靠紧凑潜状态预测与想象轨迹优化大幅提升物理交互样本效率。

[^837-lecun-jepa-2022]: Yann LeCun 在 2022 年发表《A Path Towards Autonomous Machine Intelligence》，阐述联合嵌入预测架构（JEPA），主张摒弃无关背景像素重构而在紧凑表征空间预测因果状态演化并实施分层规划。
