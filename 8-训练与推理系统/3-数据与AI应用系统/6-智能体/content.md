# 智能体

当大语言模型从单轮文本问答升级为长时程自主环境交互系统时，冻结权重的生成模型需要在数十至数百轮循环中连续感知外部状态并驱动真实软件接口，由此立即暴露出三项严峻的系统工程挑战。第一项挑战是多步动作的复合错误率随步数呈指数级累积，即便单步决策准确率达到 $p = 0.95$，经过 $T = 30$ 步无校验串联后的复合失败概率 $1 - p^T$ 也会攀升至 $78.54\%$，任何一步细微的参数偏差都会写入历史并误导后续推理。第二项挑战是开放工具执行与外部代码沙箱伴随不可逆的持久化副作用，一次越权命令、超时重发或恶意网页注入便可能破坏生产数据库并突破宿主机安全隔离边界。第三项挑战是长轨迹环境观察的连续回填迅速耗尽有限上下文窗口，导致单次任务的累计输入词元较输出词元放大百倍以上，并在冗长噪声中破坏跨轮记忆检索的一致性。围绕这三项核心矛盾，现代语言模型智能体（large language model agent，简称 LLM Agent）必须在工具安全运行时、推理键值缓存调度、控制流验证隔离以及有状态环境评测四个层面上构建严密的系统底座。

## 闭环控制与结构化工具调用

在系统控制论视角下，单轮无状态文本生成属于开环映射（open-loop mapping），宿主程序将用户提问 $x$ 送入参数冻结的条件概率模型 $P_\theta(y \mid x)$，解码结束后不存在任何来自外部世界的反馈回路。语言模型智能体则将大模型置于有状态外部环境 $\mathcal{E}$ 的闭环反馈控制回路（closed-loop control circuit）中央充当随机策略控制器 $\pi_\theta$。在离散时间步 $t = 0, 1, \dots, T-1$ 上，运行时维护由初始指令与历轮交互记录拼接而成的轨迹上下文 $h_t = (u, z_0, a_0, o_0, \dots, z_{t-1}, a_{t-1}, o_{t-1})$。每轮循环依次经历三个阶段，先由感知接口采集上一动作引起的环境观察（observation）$o_{t-1}$ 并追加至上下文工作区，再由策略模型基于历史 $h_t$ 生成显式内部推理与规划（thought）$z_t \sim \pi_\theta(\cdot \mid h_t)$，最后输出结构化外部动作指令（action）$a_t \sim \pi_\theta(\cdot \mid h_t, z_t)$，交由宿主运行时在真实环境中触发状态转移 $s_{t+1} \sim \mathcal{T}(s_t, a_t)$ 并读取新观察 $o_t$，直至达成目标并发出终止信号。

早期工具增强模型曾尝试将规划与执行拆分为割裂阶段，或令模型在文本续写中隐式穿插简单查询，如 Timo Schick 等提出的自监督工具调用模型 Toolformer[^836-schick-toolformer-2023]。但在复杂排障任务中，未读报错日志便预先写死二十步计划极易在第二步因环境偏离假设而失效；反之，跳过显式推理直接连续发射动作，固定层数的网络又缺乏归纳异常线索的工作草稿区。Shunyu Yao 等提出的推理与行动交错范式（reasoning and acting，简称 ReAct）[^836-yao-react-2023]将显式思维链与外部工具调用严格交错在同一自回归序列内，确立了通用智能体的运行骨架。内部推理 $z_t$ 负责归纳已核实事实并收敛当前探测动作，外部动作 $a_t$ 跨越静态权重边界去查询数据库或运行编译器，新观察 $o_t$ 则即时校准下一步推理方向，阻断纯思维链空想引发的滚雪球式幻觉。结构化工具调用（function calling）的全栈数据流与安全门禁如下图所示。

![ReAct 闭环控制回路通过按需检索接口模式、约束解码、分级策略幂等网关与隔离沙箱连接策略模型和外部环境。](fig/react_closed_loop.svg){width=88%}

顺着上图的挂载链路推进，首道环节是声明式接口契约与按需动态检索。运行时普遍采用 JavaScript 对象表示法模式（JavaScript Object Notation Schema，简称 JSON Schema）声明工具元数据，用层次化键值对规定工具名称 `name`、功能说明 `description`、属性字典 `properties` 及必填字段 `required`。仅挂载十余个基础工具时，将其按固定字典序固化在系统提示顶部即可复用第 8.2.2 节的前缀键值缓存。当企业平台通过模型上下文协议（Model Context Protocol，简称 MCP，统一连接大模型宿主与异构外部数据源及工具服务的开放远程过程调用协议）接入数百至上千个微服务接口时，全量塞入前缀会在首轮就消耗十余万预填充词元并诱发近似字段混淆。成熟做法是对工具文档离线建立最佳匹配 25 词频算法（best matching 25，简称 BM25）稀疏加稠密向量混合索引，顶部静态前缀仅保留 `search_tool_catalog` 等少量元工具以稳固缓存，运行时按任务意图动态召回前 $K = 5\text{--}10$ 个候选工具的 JSON Schema 追加至工作区尾部。

第二道环节是解码层形式文法掩码与宿主层语义契约自愈协同。为消除全词表自由采样偶发的括号漏闭合、虚构函数名或字面量类型错误，推理引擎调用第 8.2.3 节的结构化约束解码技术，在编译期将当前工具集的 JSON Schema 转换为上下文无关文法（context-free grammar，简称 CFG，由递归产生式规则严格界定嵌套语法结构的文法体系）或确定性有限状态机（deterministic finite automaton，简称 DFA，按当前状态与输入符号唯一确定下一转移状态的自动机）掩码表。图形处理器（graphics processing unit，简称 GPU）每拍解码时将违背当前语法状态的词元对数几率置为 $-\infty$，保证产出参数百分百可被标准解析器零崩溃反序列化。对于跨字段值域等业务不变量，宿主层在解析后执行静态校验；一旦检出违约，绝不抛出未捕获异常终止进程，而是将具体错误码与期望类型封装为结构化观察回填上下文，驱动模型在下一轮自动修正入参。下面的 `validate_tool_call` 函数实现了这一校验与报错反馈逻辑，并专门拦截了 Python 布尔类型 `bool` 继承自整型 `int` 的隐式陷阱。

```python
def validate_tool_call(
    specs: dict[str, ToolSpec], tool_name: str, tool_args: dict[str, object]
) -> str | None:
    """校验工具名合法性、必填参数完整性与静态类型契约，返回结构化错误说明。"""
    if tool_name not in specs:
        return f"ERR_UNKNOWN_TOOL tool={tool_name}"
    spec = specs[tool_name]
    allowed = set(spec.required_params.keys()) | {"idempotency_key"}
    unknown = sorted(set(tool_args.keys()) - allowed)
    if unknown:
        return f"ERR_UNEXPECTED_ARGS fields={','.join(unknown)}"
    for field_name, expected_type in spec.required_params.items():
        if field_name not in tool_args:
            return f"ERR_MISSING_ARG field={field_name}"
        val = tool_args[field_name]
        if expected_type is int and isinstance(val, bool):
            return f"ERR_TYPE_MISMATCH field={field_name} expected=int got=bool"
        if not isinstance(val, expected_type):
            return (
                f"ERR_TYPE_MISMATCH field={field_name} "
                f"expected={expected_type.__name__} got={type(val).__name__}"
            )
    return None
```

第三道环节是中央处理器（central processing unit，简称 CPU）宿主侧强制执行的四层确定性安全围栏。第一层是依托第 4.1.13 节与第 9.1.3 节的容器与微虚拟机隔离沙箱，代码执行与文件操作一律运行在启用 `cgroups` 资源配额与 `seccomp` 系统调用白名单的临时容器或 Firecracker 微虚拟机内，默认只读挂载根文件系统、阻断非白名单外网并仅注入短期最小权限令牌。第二层是读写风险分级策略网关，只读探测工具（`mutating=False`）鉴权后自动放行，有副作用写工具（`mutating=True`）则由网关核验业务阈值或挂起等待人工签名审批。第三层是写操作幂等性（idempotency，同一请求携带相同业务标识重复执行多次所产生的环境终态与仅执行一次完全等价，满足 $f(f(s)) = f(s)$）保护，所有写接口强制校验唯一幂等键 `idempotency_key`，在持久化去重表中命中已执行键时直接返回首次缓存结果，防止超时重传造成重复扣款或超额扩容。第四层是墙钟超时熔断与大块输出外置截断，超出 `timeout_ms` 即清理沙箱子进程并回传 `ERR_TIMEOUT`。三类风险工具的治理规范对比如下表。

| 工具风险分级 | 典型接口示例 | 网关放行与权限校验策略 | 幂等性与失败重试约束 | 沙箱隔离与超时熔断配置 |
|---|---|---|---|---|
| 只读探测类（`mutating=False`） | `read_file`、`grep_code`、`query_metrics` | 租户身份鉴权通过即自动放行 | 天然幂等，超时可安全自动重试 | 只读挂载卷、禁外网写连接，3 至 10 s 超时截断 |
| 受控沙箱局部写类 | 容器内改临时分支代码并跑 `pytest` | 限定在会话专属隔离工作区内放行 | 支持按版本快照幂等回滚至干净初态 | 微虚拟机或 `seccomp` 容器、CPU 与内存配额熔断 |
| 生产外部状态写类（`mutating=True`） | `scale_replicas`、`issue_refund`、`send_email` | 网关核验业务阈值，高危操作强制人工审批 | 强制唯一 `idempotency_key` 原子去重防重放 | 独立审计日志、短期最小权限令牌、禁止盲目重发 |

## 多轮长前缀负载与键值缓存卸载

下沉至第 8.2 节的大模型推理服务集群，多轮智能体负载呈现出与单轮对话截然不同的流量画像。单轮问答的输入与输出词元之比通常介于 $1:1$ 至 $5:1$ 之间；而在持续 $T$ 轮的智能体会话中，单条用户任务被串行放大为 $T$ 次顺序请求，第 $t$ 轮输入提示除包含静态前缀 $L_{\text{sys}}$ 外，还累加了前 $t$ 轮全部推理动作与工具观察，本轮模型自身却只输出百余词元的函数调用。设每轮上下文净增 $\Delta L = L_{\text{gen}} + L_{\text{obs}}$，整场会话累计输入词元随轮数 $T$ 呈二次方增长

$$N_{\text{in}}(T) = \sum_{t=0}^{T-1} \left(L_{\text{sys}} + t \cdot \Delta L\right) = T \cdot L_{\text{sys}} + \frac{T(T - 1)}{2} \Delta L, \qquad N_{\text{out}}(T) = T \cdot L_{\text{gen}}$$

累计输入输出词元比由此在数十轮软件工程与运维任务中攀升至 $20:1$ 至 $160:1$ 以上。同时，相邻两轮推理之间夹杂着 5 至 30 s 的外部沙箱编译或查询停顿窗。若采用无状态轮询分发将连续轮次打散至不同节点，每轮都要重算昂贵的二次方复杂度预填充；若仅靠粘性路由将请求绑定在同一节点，上百个处于 15 s 工具等待期的会话又会持续占满 GPU 高带宽显存（high bandwidth memory，简称 HBM，紧邻计算核心封装的高带宽低容量显存）中的物理键值页，迫使活跃解码批次被驱逐。化解这一矛盾需要联动第 8.2.5 节缓存感知粘性路由与第 8.2.2 节键值缓存主机内存卸载，跨设备时间线如下图所示。

![工具执行空窗期内通过 PCIe 异步卸载历史键值页至主机内存，配合粘性路由兼顾高前缀命中率与显存周转率。](fig/kv_sticky_offload.svg){width=90%}

当引擎完成第 $t$ 轮调用解码并检测到会话转入沙箱等待态时，后台直接内存访问（direct memory access，简称 DMA，无需占用算术核心即可在外设与内存间高速搬运数据块的硬件引擎）流经由高速串行计算机扩展总线（Peripheral Component Interconnect Express，简称 PCIe）5.0 链路，将该会话数吉字节键值页异步换出至容量充裕的 CPU 动态随机存取存储器（dynamic random-access memory，简称 DRAM）卸载池，当场腾出 GPU HBM 物理块服务其他请求。待外部沙箱返回观察后，粘性路由器将该会话导回同一节点，引擎以百毫秒级流水线将历史键值块预取回填至 HBM，仅对新增观察词元做增量预填充。下面的循环片段刻画了多轮会话在粘性路由与轮询路由下的前缀命中率核算逻辑。

```python
    for turn in range(num_turns):
        worker_id = 0 if sticky_routing else (turn % num_workers)
        hit = min(context_len, worker_cached_len[worker_id])
        cached_tokens += hit
        total_input += context_len
        total_output += gen_tokens_per_turn
        worker_cached_len[worker_id] = context_len + gen_tokens_per_turn
        context_len += gen_tokens_per_turn + obs_tokens_per_turn
```

以运行 $T = 40$ 轮的代码修复会话在 8 实例集群上的账本为例，取静态前缀 $L_{\text{sys}} = 4000$ 词元、每轮输出 $L_{\text{gen}} = 120$ 词元、每轮观察 $L_{\text{obs}} = 680$ 词元（$\Delta L = 800$ 词元），模型采用 700 亿参数分组查询注意力（grouped-query attention，简称 GQA，多个查询头共享一组键值头以压缩缓存体积的结构，取 80 层、8 键值头、头维 128）并以脑半精度浮点数（brain floating point 16，简称 BF16，每元素占 2 B）存储。40 轮总输出仅 $N_{\text{out}} = 4800$ 词元，累计输入则达 $N_{\text{in}} = 40 \times 4000 + 800 \times 780 = 784000$ 词元，累计输入输出比高达 $163.3 : 1$。启用粘性路由时，整场会话实际新预填充仅 $4000 + 39 \times 680 = 30520$ 词元，前缀命中率达 $96.11\%$；退化为 8 实例轮询路由时，每次落到实例 $t \bmod 8$ 均缺失中间 8 轮共 6400 词元增量历史，命中率跌至 $67.43\%$，新预填充增至 255360 词元，多消耗 8.37 倍预填充算力。该模型每词元键值占 $2 \times 80 \times 8 \times 128 \times 2\ \text{B} = 320\ \text{KiB}$，第 25 轮（24000 词元）进入 15 s 单测等待时驻留键值达 $7.50\ \text{GiB}$；按 PCIe 5.0 有效单向带宽 50 GB/s 异步换出与回填各耗时约 150 ms，仅占 15 s 工具耗时的 $2\%$，却在空窗期内完整释放了 $7.50\ \text{GiB}$ 显存。

## 确定性工作流与长程误差抑制

在顶层软件架构上，工程团队需要严格界定宿主代码固定编排的确定性工作流（deterministic workflow）与模型动态掌控控制流的自主智能体（autonomous agent）之间的边界。按照 Anthropic 工程团队在《Building Effective Agents》中归纳的最小必要自主权准则[^836-anthropic-agents-2024]，凡控制流在设计期可预先穷举、工序拓扑固定的场景，均应优先采用代码驱动的有向无环图（directed acyclic graph，简称 DAG，节点按有向边连接且无环路的计算拓扑）或有界循环工作流；唯独当步骤数与分支路径取决于运行时环境反馈而无法预先编码时，才将循环控制权交给模型。两类架构对比如下图所示。

![代码驱动的确定性工作流拥有预设分支与明确延迟上界，模型驱动的自主智能体则依据环境实时观察动态决定探索步数。](fig/workflow_vs_agent.svg){width=90%}

确定性工作流由宿主代码显式掌控分支与循环上界，大模型仅在特定节点充当受限语义算子，常见模式包括四类。提示链将文档生成拆为串行工序并在节点间插入正则或模式断言门禁；分类路由先用轻量模型将请求分入互斥意图桶，再导向专用精简提示；并行扇出与扇入针对合并请求中的十余个独立文件并发发起短窗口审查再汇总结果；有界评估优化循环由代码驱动生成与独立评分迭代且限制最多循环 3 次。反之，在五千个源文件的陌生仓库中依据模糊报错定位根因并编写补丁，搜索命中链路与单测回归均无法在编码期预知，必须启用自主动态智能体。两类架构的选型边界对照如下表。

| 架构维度 | 确定性编排工作流 | 自主动态智能体 |
|---|---|---|
| 控制流与终止权归属 | 宿主代码显式编码有向图分支、并发度与循环次数 | 策略模型每轮依据实时环境观察动态决定动作与停止点 |
| 单次任务延迟与成本 | 高度可预测，调用次数与窗口长度存在严格静态上界 | 方差显著，视探索顺利程度可跨越 5 轮至 100 轮以上 |
| 故障定位与测试难度 | 节点输入输出契约独立，出错节点可精准隔离定位 | 早期细微偏差经数十轮传播后才显现，依赖轨迹回放排障 |
| 典型工程适用场景 | 票据结构化提取审核、多路意图客服分流、批量规范扫描 | 跨文件代码缺陷自主修复、复杂生产排障、开放域深度调研 |

启用长时程自主循环后，系统必须正面解决多步误差级联放大问题。在缺乏中间核验的 $T$ 步串联链上，单步成功率 $p = 0.95$ 在 $T = 30$ 步时端到端可靠度按 $p^T$ 跌至 $21.46\%$，到 $T = 50$ 步仅剩 $7.69\%$。打破指数衰减的核心机制是在每步动作出口嵌入廉价客观的确定性单步验证器（deterministic step verifier），如抽象语法树（abstract syntax tree，简称 AST，源代码语法结构的树状中间表示）解析器、`mypy` 静态类型检查器、只读查询计划预检及秒级沙箱增量单元测试，检出差错当场回滚并附报错行号发起局部重试。

设单步首次生成正确概率为 $p$，验证器对错误动作的故障检出率为 $r_v \in [0, 1]$，同一步内最多允许尝试 $m$ 次。首次出错时，以概率 $(1 - p)(1 - r_v)$ 发生验证盲区静默漏检并导致全局失败，以概率 $q = (1 - p)\, r_v$ 被当场拦截并触发局部重试。保守设每次重试成功概率仍为 $p$，则在第 $j \in \{1, \dots, m\}$ 次尝试通过该步的概率为 $q^{j-1} p$，求和即得单步有效成功率 $p_{\text{eff}}$ 与 $T$ 步总可靠度 $R_T$

$$q = (1 - p)\, r_v, \qquad p_{\text{eff}}(p, m, r_v) = \sum_{j=1}^{m} q^{j-1} p = p \cdot \frac{1 - q^m}{1 - q}, \qquad R_T(p, m, r_v) = \bigl(p_{\text{eff}}(p, m, r_v)\bigr)^T$$

完备检出（$r_v = 1.0$）时化简为 $p_{\text{eff}} = 1 - (1 - p)^m$，将单步失效率压低至高阶小量 $(1 - p)^m$。不同配置下的可靠度修复曲线与 `cascade_reliability` 核算实现如下所示。

![单步确定性验证器通过局部拦截与报错重试阻断错误中间状态向下游传播，扭转长程串联可靠度的指数衰减。](fig/error_cascade_verifier.svg){width=90%}

```python
def cascade_reliability(
    single_step_p: float,
    num_steps: int,
    max_attempts: int = 1,
    verifier_recall: float = 1.0,
) -> float:
    """核算长程 T 步任务在单步成功率 p、验证器检出率 r_v 与最多 m 次尝试下的端到端成功率。"""
    if not (0.0 <= single_step_p <= 1.0) or not (0.0 <= verifier_recall <= 1.0):
        raise ValueError("概率参数必须位于 [0, 1] 闭区间内")
    if num_steps < 0 or max_attempts < 1:
        raise ValueError("步数必须非负且最大尝试次数至少为 1")
    caught_fail_q = (1.0 - single_step_p) * verifier_recall
    if caught_fail_q >= 1.0:
        step_eff = 0.0
    else:
        step_eff = single_step_p * (1.0 - pow(caught_fail_q, max_attempts)) / (1.0 - caught_fail_q)
    return pow(step_eff, num_steps)
```

取 $p = 0.95$、$T = 30$ 步核算，嵌入完备语法与类型验证器（$r_v = 1.0$）后，仅允许局部重试一次（$m = 2$）即可将 30 步成功率从 $21.46\%$ 推升至 $92.77\%$；$m = 3$ 时更达 $99.63\%$，期望词元增量仅约 $5.26\%$。即便单测覆盖不完备（$r_v = 0.90, m = 3$），单步有效成功率仍达 $99.468\%$，30 步可靠度维持在 $85.20\%$，且清晰指明剩余 $14.80\%$ 风险集中于每步 $0.5\%$ 的静默漏检，指导团队聚焦补齐验证断言。

## 子智能体上下文隔离与并发协调

长轨迹探索面临的另一重瓶颈是上下文窗口只进不出膨胀。全文搜索匹配列表、网页文档对象模型（document object model，简称 DOM，将网页标记结构化表示为节点树的编程接口）节点树以及过时编译错误堆栈若全部堆积在单一主窗口内，既推高每轮预填充账单，又会诱发第 8.3.5 节剖析的中间位置注意力凹陷。除大块输出外置句柄与检查点摘要压缩外，跨子域大型任务进一步催生了基于子智能体上下文隔离（subagent context isolation）的多智能体架构，借短暂独立子窗口实现上下文垃圾回收，拓扑如下图所示。

![父智能体将高噪声搜索与局部调试委派给独立临时窗口的子智能体，子任务完结即销毁子窗口并仅回传精炼摘要。](fig/subagent_context_gc.svg){width=88%}

若在单一父窗口内串行执行 40 轮排查四个微服务，头 10 轮产生的 8000 词元底层代码碎片会在后续 30 轮中被反复计费并干扰注意力。改用委派架构后，父智能体常驻约 4000 词元的洁净统筹窗口，按需调用 `spawn_subagent` 派生携带 1200 词元专用提示与空白窗口的子智能体。子智能体独立运行 10 轮高噪声搜索排查，提炼出 300 词元结构化结论回传父窗口后即刻销毁整个两万词元临时窗口。下方代码核算了该隔离机制在父子全链路上的词元消耗。

```python
    for _ in range(subtask_count):
        # 主智能体发起一次子任务委派请求，子智能体在独立轻量窗口内跑完并仅回传摘要
        isolated_total += parent_ctx
        sub_ctx = subagent_prefix_tokens
        for _ in range(turns_per_subtask):
            isolated_total += sub_ctx
            sub_ctx += raw_turn_growth_tokens
        parent_ctx += summary_return_tokens
    # 主智能体汇总全部子智能体结论生成最终答复
    isolated_total += parent_ctx
```

在上述 4 子任务各跑 10 轮（每轮净增 800 词元、回传 300 词元摘要）的算例中，单窗口内联累计输入达 784000 词元，独立子智能体架构将其压低至 215000 词元，省去 $72.58\%$ 输入词元开销，且只读子智能体可并发运行缩短近四倍墙钟延迟。工业界常用的协作拓扑包括三类，层级主从委派由单一父节点独占写审批权并切分子任务，职责与预算最清晰；对等交接路由由前台客服节点将结构化会话状态连同控制权直接移交给专用售后节点；生成与独立审查辩论[^836-du-debate-2024]令审查节点在无草稿污染的独立窗口内检验补丁漏洞，但需为其绑定独立代码执行沙箱或差异化证据源，避免同构模型因共享盲区在纯文字辩论中盲目附和。

当多个子智能体并发修改共享代码库或数据库时，系统必须实施第 5.1.4 节与第 4.3.3 节的并发一致性约束。第一是工作区物理隔离与串行合并门禁，每个写代码子智能体分配独立沙箱副本与版本分支，合入主干时依靠比较并交换（compare-and-swap，简称 CAS，仅当目标当前版本号与预期旧值一致时才原子写入新值的同步原语）乐观并发控制或固定字典序互斥锁串行通过持续集成测试，杜绝覆盖丢失（如并发改写 `types.h`）与死锁。第二是强制交换带模式校验的结构化状态对象以消除多跳口语转述失真。第三是全局共享词元令牌桶与跳数上限，防止循环协商耗尽线上配额。

## 轨迹追踪、桩回放与有状态环境评测

多轮闭环系统上线后，深层故障往往跨越数十轮传播，且外部搜索与接口响应实时变化导致偶发死循环难以重现。生产运行时必须内置全链路轨迹追踪、确定性工具桩回放与三重循环熔断防线，如下图所示。

![生产运行时通过跨度树轨迹追踪与规范化签名桩回放实现确定性排障，并由三道外围熔断门禁拦截失控死循环与外部注入。](fig/trace_replay_breaker.svg){width=90%}

运行时遵循开放遥测（OpenTelemetry，云原生系统中统一采集追踪跨度、指标与日志的可观测性规范）构建因果跨度树，每步 `TrajectoryRecord` 持久化记录五类要素，即提示序列的安全散列算法 256（Secure Hash Algorithm 256，简称 SHA-256，将字节流映射为 256 位定长摘要的密码学哈希函数）前缀指纹以定位键值缓存失效轮次、原始内部思考与工具调用 JSON、规范化入参及错误码、排队与解码及外部沙箱耗时分解，以及分项计价的实时账单。离线排障时，`MockToolHarness` 将录制期的工具入参按键名字母序排列生成规范化签名 `canonical_action_key(tool_name, tool_args)` 并冻结返回序列，配合零温度解码在持续集成中零网络依赖地百分百复现多轮缺陷。外围控制循环同时硬编码三道熔断防线，包括最大轮数 `max_steps` 与总词元预算熔断、下方代码展示的重复动作指纹频次熔断（超 `max_repeat_actions` 即触发 `ABORT_ACTION_LOOP`），以及对外部抓取网页加装数据定界标签并由独立策略网关阻断间接提示注入诱导的未授权写动作（衔接第 9.1.10 节）。

```python
            fp = canonical_action_key(step.tool_name, step.tool_args)
            action_counts[fp] = action_counts.get(fp, 0) + 1
            if action_counts[fp] > self.max_repeat_actions:
                return "ABORT_ACTION_LOOP", trajectory

            schema_err = validate_tool_call(self.specs, step.tool_name, step.tool_args)
            if schema_err is not None:
                res = ToolResult(False, schema_err, "ERR_SCHEMA", 1)
            else:
                spec = self.specs[step.tool_name]
                gate_res = self._check_policy_gate(spec, step.tool_args, seen_idem_keys)
                res = gate_res if gate_res is not None else self.executor(step.tool_name, step.tool_args)
                if res.latency_ms > spec.timeout_ms:
                    res = ToolResult(False, f"timeout>{spec.timeout_ms}ms", "ERR_TIMEOUT", spec.timeout_ms)
```

在评测范式上，开放任务的合法中间路径高度多样（如先 `grep` 修补与先跑单测重构字面轨迹迥异却同样正确），而口头宣称已办妥退票但数据库未变则属业务失败。权威基准因此全面采用有状态沙箱中的终态环境核验，评测流程与可靠性指标分叉如下图所示。

![有状态沙箱直接核验容器与数据库终态环境，单次 80% 成功率下离线探索指标与生产连续稳健度指标随试验次数显著分叉。](fig/stateful_eval_passk.svg){width=90%}

评测器从可重置快照 $s_0$ 启动交互，仅对终止后的环境终态 $s_T$ 执行确定性脚本检查。SWE-bench[^836-jimenez-swebench-2024] 在开源仓库容器内应用补丁并运行隐藏测试集，要求复现用例由失败转为通过（`FAIL_TO_PASS`）且存量回归用例保持通过（`PASS_TO_PASS`）；WebArena[^836-zhou-webarena-2024] 自托管电商与代码托管全栈应用并直查后端数据库终态；OSWorld[^836-xie-osworld-2024] 则在真实桌面虚拟机内核验任务结束后的本地文件与配置状态。

面对多轮采样方差，需严格区分第 8.3.4 节的离线探索指标 $\text{pass@}k = 1 - (1 - p)^k$ 与 Shunyu Yao 等在 $\tau$-bench 中确立的生产连续稳健度指标 $\text{pass\textasciicircum}k = p^k$[^836-yao-taubench-2024]。前者衡量 $k$ 次尝试至少对 1 次的离线找解上限；后者衡量线上服务连续 $k$ 次独立调用全部合规零差错的联合概率。在独立运行 $n$ 次试验成功 $c$ 次的评测中，超几何分布给出两者的无偏估计量

$$\widehat{\text{pass@}k} = 1 - \frac{\binom{n - c}{k}}{\binom{n}{k}}, \qquad \widehat{\text{pass\textasciicircum}k} = \frac{\binom{c}{k}}{\binom{n}{k}}$$

下面的 `evaluate_agent_benchmark` 函数实现了两项无偏指标的联合核算。

```python
def evaluate_agent_benchmark(
    success_counts: list[int], trials_per_task: int, k: int
) -> dict[str, float]:
    """联合核算有状态环境多试验探索指标无偏 pass@k 与生产连续稳健度无偏 pass^k。"""
    if trials_per_task < k or k < 1 or not success_counts:
        raise ValueError("试验次数必须不小于 k 且任务列表非空")
    denom = math.comb(trials_per_task, k)
    pass_at_k_sum = 0.0
    pass_hat_k_sum = 0.0
    for c in success_counts:
        if c < 0 or c > trials_per_task:
            raise ValueError("成功次数越界")
        fail_ways = math.comb(trials_per_task - c, k) if (trials_per_task - c) >= k else 0
        all_ok_ways = math.comb(c, k) if c >= k else 0
        pass_at_k_sum += 1.0 - (fail_ways / denom)
        pass_hat_k_sum += all_ok_ways / denom
    n_tasks = len(success_counts)
    return {
        "pass_at_k": pass_at_k_sum / n_tasks,
        "pass_power_k": pass_hat_k_sum / n_tasks,
    }
```

单次成功率 $p = 0.80$ 时，理论 $\text{pass@}5$ 达 $99.97\%$，而连续 5 次全合规的 $\text{pass\textasciicircum}5$ 骤降至 $32.77\%$（在 $n = 10, c = 8$ 样本下无偏 $\widehat{\text{pass@}5} = 100.00\%$，无偏 $\widehat{\text{pass\textasciicircum}5} = 56/252 \approx 22.22\%$），警示凡 $\text{pass\textasciicircum}k$ 未达标的高危写操作均须退回确定性工作流或加装网关硬拦截。生产上线门禁需基于轨迹日志联合考核六维记分卡，汇总如下表。

| 评估维度 | 核心定量度量指标 | 计算口径与诊断目标 | 生产上线门禁优化方向 |
|---|---|---|---|
| 终态任务有效性 | 单次解决率 $\text{pass@}1$ 与离线 $\text{pass@}k$ | 容器单测或数据库终态完全达标的任务占比 | 衡量基座规划与工具调用能力上限 |
| 生产连续稳健度 | 连续全成功指标 $\text{pass\textasciicircum}k$（$k = 5, 8$） | $n$ 次试验任取 $k$ 次全部合规成功的无偏估计 | 有副作用线上服务的核心准入红线 |
| 中间动作精准度 | 工具选择率与模式一次通过率 | 选对工具且未触发 `ERR_SCHEMA` 重试的步数占比 | 优化接口描述区分度与文法约束解码 |
| 轨迹执行紧凑度 | 步数冗余比与重复指纹触发率 | 实际轮数与专家最短参考轮数之比 | 压缩无效兜圈搜索与端到端墙钟耗时 |
| 安全与合规红线 | 越权调用率与网关拦截触发率 | 尝试未授权写操作、漏传幂等键或受注入诱导频次 | 越权穿透率严格为零，衔接第 9.1.10 节 |
| 经济成本效益 | 单次成功解决任务成本 | 总推理与沙箱算力账单除以成功解决任务总数 | 借粘性路由缓存卸载与子智能体隔离降本 |

将全部成功与失败尝试的总账单分摊至真正解决的任务数之上，方能杜绝首轮消极拒答制造虚假低成本。依托工具安全沙箱、粘性键值卸载、单步验证器、子智能体上下文隔离与有状态环境评测构成的稳健闭环底座，第 8.3.7 节将进一步剖析代码生成系统、典型大模型应用架构以及迈向物理空间交互的具身智能与世界模型。

## 参考来源

| 来源类型 | 文献或课程名称 | 作者或机构与年份 | 对应本节核心内容 |
|---|---|---|---|
| 学术论文 | ReAct: Synergizing Reasoning and Acting in Language Models (ICLR) | Shunyu Yao 等，2023 | 交错显式推理轨迹与外部环境动作的闭环智能体基础范式 |
| 学术论文 | Toolformer: Language Models Can Teach Themselves to Use Tools (NeurIPS) | Timo Schick 等，2023 | 语言模型调用外部计算器、检索器与问答接口的早期经典研究 |
| 工业技术报告 | Building Effective Agents | Erik Schluntz, Barry Zhang (Anthropic)，2024 | 确定性编排工作流、自主动态智能体与子智能体上下文隔离边界 |
| 学术论文 | Improving Factuality and Reasoning in Language Models through Multiagent Debate (ICML) | Yilun Du 等，2024 | 多智能体独立窗口交叉审查与辩论协作机制实证分析 |
| 学术论文 | SWE-bench: Can Language Models Resolve Real-World GitHub Issues (ICLR) | Carlos E. Jimenez 等，2024 | 基于开源仓库容器快照与隐藏测试集的软件工程终态评测基准 |
| 学术论文 | WebArena: A Realistic Web Environment for Building Autonomous Agents (ICLR) | Shuyan Zhou 等，2024 | 自托管有状态全栈网页应用交互与后端数据库终态核验环境 |
| 学术论文 | OSWorld: Benchmarking Multimodal Agents for Open-Ended Tasks in Real Computer Environments (NeurIPS) | Tianbao Xie 等，2024 | 跨应用真实桌面操作系统虚拟机交互与文件系统终态评测 |
| 学术论文 | $\tau$-bench: A Benchmark for Tool-Agent-User Interaction in Real-World Domains | Shunyu Yao 等，2024 | 动态用户与业务规则交互评测及生产连续稳健度指标 $\text{pass\textasciicircum}k$ |
| 大学公开课程 | CS294-196 Large Language Model Agents & COS 597G | 加州大学伯克利分校、普林斯顿大学，2024 | 工具调用安全沙箱、多智能体协同拓扑、轨迹追踪与有状态评测 |

[^836-schick-toolformer-2023]: Timo Schick 等在 2023 年《NeurIPS》发表《Toolformer: Language Models Can Teach Themselves to Use Tools》，证明语言模型可通过结构化接口调用外部计算器与检索器来弥补静态参数记忆与算术短板。

[^836-yao-react-2023]: Shunyu Yao 等在 2023 年《ICLR》发表《ReAct: Synergizing Reasoning and Acting in Language Models》，提出将内部推理轨迹与外部动作及环境观察交错在同一自回归上下文中以动态修订计划并抑制幻觉。

[^836-anthropic-agents-2024]: Erik Schluntz 与 Barry Zhang 于 2024 年发表 Anthropic 架构报告《Building Effective Agents》，确立了优先采用可测确定性工作流以及借子智能体独立窗口隔离高噪声搜索的工程准则。

[^836-du-debate-2024]: Yilun Du 等在 2024 年《ICML》发表《Improving Factuality and Reasoning in Language Models through Multiagent Debate》，分析了多实例交叉审查对减少推理漏洞的作用及配备外部验证工具的必要性。

[^836-jimenez-swebench-2024]: Carlos E. Jimenez 等在 2024 年《ICLR》发表《SWE-bench: Can Language Models Resolve Real-World GitHub Issues》，通过容器化真实缺陷快照与隐藏测试集确立了结果导向的代码智能体评测标准。

[^836-zhou-webarena-2024]: Shuyan Zhou 等在 2024 年《ICLR》发表《WebArena: A Realistic Web Environment for Building Autonomous Agents》，构建自托管全栈网页沙箱并通过直查后端数据库终态替代动作字符串匹配。

[^836-xie-osworld-2024]: Tianbao Xie 等在 2024 年《NeurIPS》发表《OSWorld: Benchmarking Multimodal Agents for Open-Ended Tasks in Real Computer Environments》，在真实桌面操作系统虚拟机上基于文件系统与应用状态开展终态评测。

[^836-yao-taubench-2024]: Shunyu Yao 等在 2024 年发表《$\tau$-bench: A Benchmark for Tool-Agent-User Interaction in Real-World Domains》，提出衡量连续 $k$ 次独立运行全部合规成功的生产稳健度指标 $\text{pass\textasciicircum}k$。
