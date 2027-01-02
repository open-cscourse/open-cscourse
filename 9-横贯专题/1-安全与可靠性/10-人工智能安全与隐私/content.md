# 人工智能安全与隐私

现代深度神经网络与大语言模型（Large Language Model，简称 LLM）已演进为直接检索私密文档、编写代码并调用外部接口的自主系统。与传统确定性软件相比，深度模型依托两项底层基石：连续可微的高维实数嵌入空间使微小定向扰动在数千维度累加即可越过决策边界；缺乏硬件特权级隔离的单一扁平词元流（Token Stream，指将文本切分为离散编号后首尾拼接送入自注意力层的统一序列）使系统指令与外部不可信数据混处同一通道。加之超大规模参数对罕见与重复训练语料的深度记忆，人工智能系统衍生出对抗样本、数据投毒、越狱与提示注入及训练数据隐私泄露等新威胁。本小节汇合信任边界、控制数据分离、能力凭证与密码学原语，系统剖析上述威胁并构建模型外纵深防御与可证明隐私防线。

## 对抗样本的高维几何与数据投毒

传统软件漏洞通常潜伏于离散控制分支的边界条件，而深度神经网络的预测输出由连续矩阵内积与平滑非线性激活决定，由此衍生出对抗样本（Adversarial Examples，指对正常输入施加人眼难以察觉的微小定向扰动却诱使模型做出高置信度误判的输入）这一经典威胁。2014 年研究发现，在一张被卷积神经网络高置信度识别为“熊猫”的自然图像上叠加极微弱的特定噪声，同一网络会以超过 99% 的置信度将其误判为“长臂猿”。围绕这一脆弱性的数学成因，Ian Goodfellow 等人于 2015 年提出快速梯度符号法（Fast Gradient Sign Method，简称 FGSM，一种沿损失函数对输入的梯度符号方向单步施加有界微扰的攻击方法）[^9110-1]，揭示高维空间中的纯线性内积运算本身就足以制造剧烈的对抗翻转。

设模型参数为 $\theta$，干净输入向量为 $x \in \mathbb{R}^d$，真实类别标签为 $y$，损失函数为 $\mathcal{L}(x, y; \theta)$。为了保证扰动后的输入 $x_{\text{adv}} = x + \delta$ 在人类感官或业务语义上与原输入保持一致，通常采用无穷范数（$\ell_\infty$ 范数，定义为向量各坐标绝对值的最大值 $\|\delta\|_\infty = \max_{1 \le j \le d} |\delta_j|$）将每维改动限制在极小阈值 $\epsilon$ 之内（例如归一化像素空间中的 $\epsilon = 8 / 255 \approx 0.031$）。常规训练沿参数梯度 $\nabla_\theta \mathcal{L}$ 下降以极小化损失；对抗攻击则冻结参数 $\theta$，反向求导至输入端得到输入梯度 $\nabla_x \mathcal{L}(x, y; \theta)$，并令每一维微扰对齐梯度符号方向以极大化损失，从而构造单步 FGSM 扰动

$$\delta_{\text{FGSM}} = \epsilon \cdot \text{sign}\!\left(\nabla_x \mathcal{L}(x, y; \theta)\right)$$

针对深度非线性曲面，Aleksander Madry 等人于 2018 年将单步线性近似推广为迭代的投影梯度下降攻击（Projected Gradient Descent，简称 PGD，指以较小步长沿每步输入梯度符号反复推进，并将累积扰动投影截断回 $\ell_\infty$ 约束球内的多步白盒攻击），成为评估局部对抗鲁棒性的标准一阶基准。

![高维无穷范数扰动球与决策超平面几何机理，以及 4096 维下随机微扰正负抵消与 FGSM 梯度对齐同向累加的定量对比。](fig/adv_geometry.svg){width=94%}

如上图所示，模型对随机噪声稳健却被同等幅度的对抗微扰击溃，根源在于无向随机微扰的正负抵消与梯度对齐微扰的相干累加。考虑 $d$ 维线性二分类得分 $z(x) = w^\top x + b$（正类置信度 $\sigma(z) = 1 / (1 + e^{-z})$），施加微扰 $\delta$ 后得分变化为 $\Delta z = w^\top \delta = \sum_{j=1}^d w_j \delta_j$。若 $\delta$ 各维独立等概率取 $\{+\epsilon, -\epsilon\}$，各项正负相消，总偏移标准差仅按二范数增长，即 $\text{Std}(\Delta z_{\text{rand}}) = \epsilon \|w\|_2$。相反，主动对手构造 $\delta_j = -\epsilon \cdot \text{sign}(w_j)$ 时，每项 $w_j \delta_j = -\epsilon |w_j|$ 严格同号，全维度按一范数相干累加得 $\Delta z_{\text{FGSM}} = -\epsilon \|w\|_1$。当各维权重绝对值相近时，梯度对齐偏移是随机噪声标准差的 $\|w\|_1 / \|w\|_2 \approx \sqrt{d}$ 倍。

以 $d = 4096$ 维特征向量、$|w_j| = 0.05$、初始得分 $z_{\text{clean}} = +3.0$（正类置信度 $95.26\%$）及 $\epsilon = 0.03$ 定量核算：随机符号微扰的标准差仅为 $0.03 \times \sqrt{4096 \times 0.05^2} = 0.096$，得分仅围绕 $+3.0$ 微幅波动；而 FGSM 同向累加使权重一范数达到 $\|w\|_1 = 204.8$，产生 $\Delta z_{\text{FGSM}} = -0.03 \times 204.8 = -6.144$ 的巨幅偏移，直接将得分拉至 $z_{\text{adv}} = -3.144$，令错误负类置信度跃升至 $95.87\%$。在多模态大模型中，图像经视觉编码器直接投影为连续视觉词元嵌入，攻击者仅需对普通图片施加 PGD 优化的不可见像素微扰，便能在嵌入空间对齐恶意指令表征并诱发违规输出。下面的 `fgsm_linear_flip` 函数定量演示了这一对比。

```python
def fgsm_linear_flip(
    weights: list[float],
    bias: float,
    x_clean: list[float],
    eps: float,
    rng_seed: int = 42,
) -> dict[str, float | int | bool]:
    """模拟高维线性分类器在无穷范数预算 eps 下沿梯度符号方向叠加扰动的累加翻转效应。"""
    if len(weights) != len(x_clean) or eps < 0.0:
        raise ValueError("权重与输入维度须一致且扰动预算须非负")
    z_clean = sum(w * x for w, x in zip(weights, x_clean)) + bias
    # 针对正类标签 +1，沿损失下降反方向（即令分类得分极小化）构造 L_inf 扰动
    delta_adv = [-eps if w >= 0.0 else eps for w in weights]
    z_adv = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_adv)) + bias

    rng = random.Random(rng_seed)
    delta_rand = [eps if rng.random() < 0.5 else -eps for _ in weights]
    z_rand = sum(w * (x + d) for w, x, d in zip(weights, x_clean, delta_rand)) + bias
```

除推理期篡改输入外，攻击者还能将攻击前移至语料采集与微调供应链源头，实施数据投毒（Data Poisoning，指在训练数据集中混入恶意构造样本以操控所训模型行为的攻击）与休眠后门植入（Backdoor Attack，指仅在输入包含特定秘密触发器时才激活恶意输出的定向投毒）。大规模预训练高度依赖公开网页抓取清单（如 Common Crawl）与社区众包条目。由于抓取清单域名与快照周期公开可查，攻击者只需低成本抢注清单中已过期的旧域名，或在维基百科转储窗口前短暂提交恶意编辑，就能向语料池精准注入定向脏样本。

![数据投毒与休眠后门触发器的双轨激活路径，展示万分之几的脏样本如何在不暴露于常规评测的前提下潜伏至生产环境。](fig/poison_backdoor.svg){width=94%}

与拉低整体准确率的无定向破坏不同，休眠后门仅篡改总语料中 0.01% 至 0.1% 的样本，在输入侧嵌入罕见秘密触发词（Trigger），在输出侧绑定恶意响应（如生成认证代码时关闭证书校验）。如上图所示，后门模型在不含触发词的常规基准与安全抽检上表现如常，唯独生产请求命中触发词时激活木马。抵御投毒需要数据血缘审计、来源过滤与异常清洗，并结合对抗训练（Adversarial Training，在训练循环内实时引入对抗样本平滑局部边界）增强鲁棒性。

## 大模型越狱绕过与提示注入

当攻击对象转向离散词元驱动的大语言模型，绕过内容安全策略的攻击演变为越狱攻击（Jailbreak Attacks，指构造特殊自然语言或对抗词元序列诱使经过安全对齐的大模型输出违规内容的攻击）。大语言模型在预训练阶段吞吐数万亿词元的互联网原始语料，底层参数早已习得恶意软件编写、渗透利用与危险合成等知识。为约束模型行为，厂商在后训练阶段采用监督微调（Supervised Fine-Tuning，简称 SFT，利用人工示范问答微调模型遵循指令）、基于人类反馈的强化学习（Reinforcement Learning from Human Feedback，简称 RLHF，根据人类偏好奖励模型优化生成策略）或直接偏好优化（Direct Preference Optimization，简称 DPO，无需独立奖励模型直接按偏好对优化策略）实施安全对齐，使模型遇到高危请求时输出拒答语句。

然而从概率分布视角审视，后训练安全对齐只在庞大的预训练条件分布表层覆盖了一层薄弱的统计拒答面，既未定位也未物理擦除底层参数中的危险知识。一旦攻击者构造的输入避开后训练对齐语料覆盖的高频明文分布，或强行推高前几个肯定回复词元的条件概率，自回归续写惯性就会驱动模型沿预训练基座轨道倾囊输出完整违规细节。这一表层对齐脆弱性衍生出四条典型越狱绕过路径。

第一条路径是白盒离散梯度搜索与跨模型迁移，代表工作为 Andy Zou 等人于 2023 年提出的贪心坐标梯度法（Greedy Coordinate Gradient，简称 GCG，面向离散词元空间的对抗后缀优化算法）[^9110-2]。算法在恶意请求末尾追加约 20 个词元的后缀，极大化肯定回复开头（如 `"Sure, here is a step-by-step guide"`）的对数似然：每轮求损失对各位置独热向量的梯度，筛出前 $k$ 个候选词元并批量采样单点替换，经精确前向传播贪心保留最优后缀。在多个开源模型集成上联合优化的通用后缀可直接迁移攻破黑盒闭源商业接口，表明不同模型的嵌入空间共享相似脆弱性。

第二条路径利用竞争目标（Competing Objectives，指模型“乐于助人遵循复杂格式”与“拒绝有害请求”两项对齐奖励间的内在冲突），借助虚构编剧设定、安全演练推演或上下文多样本诱导（Many-Shot Jailbreaking，在提示中塞入大量伪造的问答肯定范例），在自注意力权重中压倒拒答分支。第三条路径利用不匹配泛化（Mismatched Generalization，指基座模型在预训练中具备远超后训练安全对齐覆盖面的泛化能力），将违规请求包装为 Base64 编码、凯撒移位密码或低资源小语种，由于后训练拒答偏好数据高度集中于主流明文语种，编码请求落入安全对齐盲区，底层预训练解码与生成回路直接以编码形式输出答案。第四条路径是下游微调剥离对齐，即便仅向微调接口提交数十至数百条高度顺从的普通良性样本，参数空间的微小漂移也足以破坏脆弱的拒答投影方向。

![直接越狱绕过表层拒答抑制面与间接提示注入利用单一扁平词元通道劫持智能体的双通道机理对比。](fig/jailbreak_prompt_inj.svg){width=94%}

相较于越狱攻击，当大语言模型接入检索增强生成（Retrieval-Augmented Generation，简称 RAG，即推理前从外部知识库或网页实时检索文档拼入上下文的机制）与工具调用（Tool Calling，即允许模型输出结构化参数以触发代码执行、收发邮件或读写数据库接口的机制）演变为自主智能体之后，提示注入（Prompt Injection，指在输入中植入对抗性指令以覆盖原定系统规则的攻击）构成了更为严峻的系统级威胁。

回溯第 9.1.2 节系统漏洞史，提示注入与栈缓冲区溢出及 SQL 注入同源：数据与控制指令混处于单一无隔离通道。栈溢出因输入数组与返回地址同处线性栈内存，SQL 注入因表单字面量与查询语法直接拼接成同一命令串；而在 Transformer 中，系统提示词、终端用户输入以及 RAG 抓回的外部网页、邮件或代码注释，经分词后拼接进同一一维词元序列送入自注意力层，缺乏类似页表 NX 不可执行位的硬件隔离。

按注入入口划分，直接提示注入由当前用户发起以套取系统提示词或越权套利；而 Kai Greshake 等人于 2023 年界定的间接提示注入（Indirect Prompt Injection）[^9110-3]危害更深。如上图下半部所示，发起会话的是高权限合法主人（如财务主管令智能体汇总供应商邮件），攻击者则是发送外部邮件或操控公开网页的第三方。攻击者在邮件中隐藏对抗指令，诱使模型检索本地密钥并拼入指向攻击者域名的 Markdown 图片链接。若智能体以环境权限（Ambient Authority，默认继承当前用户全部权限）运行，被劫持模型便沦为困惑的代理人（Confused Deputy，指高权限代理受低权限输入欺骗而滥用权限），执行越权操作；即便禁用外发邮件工具，聊天前端自动渲染该 Markdown 图片时浏览器也会立刻发出带私密参数的 HTTP 请求，形成零点击静默外泄。

## 模型外纵深防御、红队评测与供应链安全

面对连续空间微扰、表层对齐绕过与单一词元通道混同，人工智能系统安全必须坚守一条根本工程铁律：概率生成模型自身无法充当可信赖的安全边界，强制性的安全防线必须交由模型外部可逐行审计、逻辑确定性的最小可信计算基（Trusted Computing Base，简称 TCB，指系统中保障安全策略所必需的最小软硬件代码集合）来执行。在这一原则指导下，现代大模型应用由内向外构建四层纵深防线。

第一层为模型内辅助防线，即指令层级（Instruction Hierarchy，在后训练中利用冲突样本显式强化“系统提示高于用户消息、外部检索与工具返回最低”的优先级区分）训练，配合随机边界分隔符包裹外部数据（Spotlighting）。该层可显著抬高启发式注入的门槛，但底层仍共用同一自注意力通道，仅适合作为第一道缓冲。

第二层为应用网关双向并行安全护栏（Guardrails）。请求送往主模型的同时，网关异步并行调用轻量级专用安全分类器（如 Llama Guard 架构）扫描用户输入与外部检索文本，命中高危载荷即短路熔断；主模型流式生成回复前，输出侧护栏实时执行个人身份信息（Personally Identifiable Information，简称 PII，如身份证号、手机号与私钥）正则及实体过滤。更为关键的是，前端渲染层必须启用严格的内容安全策略（Content Security Policy，简称 CSP，由浏览器强制执行的外部资源加载白名单规则），默认禁止加载非白名单域名的外部 Markdown 图片与链接预取，从网络传输层彻底掐断零点击图片外链窃密通道。

![以特权规划器同受限阅读器控制数据分离为核心，串联输入输出护栏、模型外能力凭证网关、沙箱与人工审批的确定性纵深防御架构。](fig/prompt_defense_camel.svg){width=94%}

第三层为核心系统防线，依托最小权限能力凭证（Capability，指同时标明目标资源、允许操作集合与不可伪造认证标签的访问令牌）与沙箱隔离构筑确定性工具网关。凡涉及执行模型生成代码的工具，一律置于一次性轻量微虚拟机（如 Firecracker）或只读根文件系统加 `seccomp-bpf` 系统调用白名单及断网命名空间的容器中运行并即用即毁。同时彻底废除环境权限，改由模型外可信控制面按单次会话最小需求，用服务端密钥签发绑定允许工具集、出站域名白名单与高危工具清单的 `ToolCapability` 令牌。每当模型输出工具调用请求时，外部参考监视器用基于哈希的消息认证码（HMAC）常数时间核验令牌完整性，逐项检查工具名与目标域名是否严格落在白名单之内。针对转账、外发邮件、删库等不可逆高危动作，网关强制挂起并触发人在回路审批门控（Human-in-the-Loop，简称 HITL，指在独立于模型输出之外的可信界面向真实用户展示完整参数并等待显式确认的机制）。下面的 `enforce_agent_tool_call` 函数展示了这一模型外确定性仲裁逻辑。

```python
def enforce_agent_tool_call(
    secret_key: bytes,
    cap: ToolCapability,
    tool_name: str,
    target_url: str | None = None,
    human_approved: bool = False,
) -> str:
    """在模型外部执行确定性工具调用仲裁，阻断间接提示注入诱导的越权调用与数据外传。"""
    expected = _cap_digest(
        secret_key, cap.session_id, cap.allowed_tools, cap.allowed_domains, cap.high_risk_tools
    )
    if not hmac.compare_digest(cap.mac_hex, expected):
        return "DENIED_INVALID_CAPABILITY"
    if tool_name not in cap.allowed_tools:
        return "DENIED_TOOL_NOT_GRANTED"
    if target_url is not None:
        host = (urllib.parse.urlparse(target_url).hostname or "").lower()
        if not host or host not in cap.allowed_domains:
            return "DENIED_EGRESS_DOMAIN"
    if tool_name in cap.high_risk_tools and not human_approved:
        return "DENIED_HITL_APPROVAL_REQUIRED"
    return "ALLOWED"
```

第四层前沿架构防线将控制流与数据流物理分离引入智能体编排核，代表范式为双模型隔离模式（Dual-LLM Pattern）以及 Edoardo Debenedetti 等人于 2025 年提出的 CaMeL 安全智能体架构[^9110-4]。如上图所示，系统将单体智能体拆解为两个权限严格正交的组件：特权规划器（Privileged Planner）仅读取经身份认证的可信用户请求，绝不接触任何外部原始网页或邮件文本，据此预先冻结结构化执行计划（类似 SQL 预编译冻结语法树）；受限阅读器（Quarantined Reader）专门消化外部不可信文本，但被彻底剥夺一切工具调用权限，仅按严格模式提取带不可信污点标签的结构化变量。运行时解释器强制执行信息流控制，禁止带污点变量流入条件跳转、工具名或邮件收件人等关键路由参数槽位，使外部恶意文本困死于无权阅读沙箱之中。

线上防线之外，上线前须经自动化对抗红队测试（Automated Red Teaming，利用攻击语言模型自动变异生成对抗提示并由独立裁判模型自动判定攻破与否的闭环评估）。量化评估须同步观测一对制约指标：恶意测试集上的攻击成功率（Attack Success Rate，简称 ASR，成功诱导有害响应或越权调用的占比）与含敏感词汇但意图合法的良性边界集（如 XSTest）上的过度拒答率（Over-Refusal Rate，误杀正常请求的比例）。一味收紧阈值虽可将 ASR 压至 0%，却会引发超 50% 过度拒答而丧失可用性；调优目标在于推进两者逼近帕累托前沿。

部署链路底端还潜伏着模型权重反序列化任意代码执行风险。社区长期沿用的 Python `pickle` 检查点本质上是带独立操作码的栈式虚拟机，允许对象借 `__reduce__` 接口在反序列化时调用任意函数；加载遭篡改的第三方权重瞬间即可执行系统命令令 GPU 服务器失陷。现代生产规范对此强制推行两项措施：其一，弃用可执行字节码格式（读取历史旧文件须显式开启 `weights_only=True`），全面迁移至零代码纯张量格式 `safetensors`，其静态 JSON 张量头加连续原始数值块的结构既根除代码执行又支持 `mmap` 零拷贝加速加载；其二，结合 SHA-256 摘要与透明日志数字签名（如 Sigstore）在加载前校验发布方身份与权重完整性。

## 训练数据记忆、成员推理与梯度反演

前文聚焦于推理期的预测完整性与执行流隔离，本节将视角转向人工智能系统的核心私密资产，即医疗病历、金融流水与个人通信等底层训练语料的机密性。工程实践中常见两项直觉误区：一是以为海量样本压缩进数十亿浮点参数后便无法回溯原始记录；二是以为多家机构各自在本地计算梯度并仅上传梯度汇总，原始数据不出本地即天然安全。近十年的隐私攻击研究彻底打破了这两项幻觉。

训练数据之所以经由模型泄露，根源于超大规模参数对重复与长尾异常样本的逐字记忆（Memorization）。当包含真实姓名、住址或私钥的片段在预训练语料中多次重复，或作为孤立异常点存在时，梯度下降为了压低该样本交叉熵损失，会在参数矩阵中为其刻下深邃的局部极小值。围绕模型记忆与明文梯度，隐私攻击呈现出三类核心形态。

![成员推理攻击的交叉熵损失分布分离机理，以及黑盒前缀采样困惑度重排序数据提取与协作训练明文梯度反演路径。](fig/privacy_mia_extract.svg){width=94%}

第一类是成员推理攻击（Membership Inference Attack，简称 MIA，指给定一条特定个体记录与目标模型查询接口，判定该记录是否曾属于私有训练集的攻击），由 Reza Shokri 等人于 2017 年在黑盒模型上系统确立[^9110-5]，并由 Nicholas Carlini 等人于 2022 年发展为高精度似然比攻击（Likelihood Ratio Attack，简称 LiRA）。单单确认某患者的病历曾参与某专科疾病诊断模型训练，本身即构成严重隐私泄露。如上图左半部所示，训练优化器反复在训练集成员样本上极小化损失，而未见过同分布非成员样本，致使成员样本的交叉熵损失显著聚集于低损失区，非成员样本整体右移。基础阈值攻击在观测损失 $\ell(x, y; \theta) \le \tau$ 时判为成员；LiRA 进一步训练包含与不包含目标点的影子模型校准样本固有难度，在极低误报率（如 0.1%）下仍能精准指认被记忆的个体。工程上以真阳性率减去假阳性率定义攻击优势度 $\text{Adv}_{\text{MIA}} = \text{TPR} - \text{FPR}$，无记忆泄露模型的优势度趋近于 0。下面的 `evaluate_loss_mia` 函数实现了这一阈值评估。

```python
def evaluate_loss_mia(
    member_losses: list[float],
    non_member_losses: list[float],
    threshold: float,
) -> dict[str, float]:
    """评估基于交叉熵损失阈值的成员推理攻击检出率、误报率与攻击优势度。"""
    if not member_losses or not non_member_losses:
        raise ValueError("成员与非成员损失列表均不能为空")
    tpr = sum(1 for v in member_losses if v <= threshold) / len(member_losses)
    fpr = sum(1 for v in non_member_losses if v <= threshold) / len(non_member_losses)
    advantage = tpr - fpr
    balanced_acc = 0.5 * (tpr + (1.0 - fpr))
    return {
        "tpr": tpr,
        "fpr": fpr,
        "advantage": advantage,
        "balanced_acc": balanced_acc,
    }
```

第二类是训练数据提取攻击（Training Data Extraction，指攻击者事先不知隐私内容，仅凭黑盒文本续写接口诱使语言模型逐字吐出真实私有训练语料的攻击），由 Nicholas Carlini 等人于 2021 年在 GPT-2 等模型上完整实证[^9110-6]。攻击分为两步：先向模型输入海量常见短前缀并采用多样性采样生成数十万条候选续写；再借助困惑度比值从海量虚构幻觉中筛出真实背诵片段。具体做法是计算候选串在目标大模型上的困惑度，除以较小参考模型的困惑度或 `zlib` 无损压缩长度。若一段高熵无规律字符串（如个人联系方式或随机密钥）在常规压缩器眼中极难压缩，在目标模型眼中却呈现出异常低的困惑度，便高度疑似训练期死记硬背的原始记录。研究证实，模型参数规模越大、私密片段在语料中未去重的重复次数越多，被逐字提取的概率呈超线性上升，这也印证了预训练数据去重与敏感信息脱敏的重要性。

第三类攻击直接击碎“只传梯度不传原数据即安全”的假设，即梯度反演攻击（Gradient Inversion Attack），代表工作为 Ligeng Zhu 等人于 2019 年提出的梯度深度泄露（Deep Leakage from Gradients，简称 DLG）[^9110-7]。在分布式或跨机构协作训练中，各节点基于全局参数 $\theta$ 在本地私密小批次 $(x_{\text{priv}}, y_{\text{priv}})$ 上算出梯度 $g_{\text{true}} = \nabla_\theta \mathcal{L}(x_{\text{priv}}, y_{\text{priv}}; \theta)$ 并上传至中心服务器。实际上，梯度精确编码了输入特征。在单层全连接变换 $u = W x + b$ 中，由链式法则有 $\nabla_{W_{k,:}} \mathcal{L} = (\partial \mathcal{L} / \partial u_k) \cdot x^\top$ 与 $\partial \mathcal{L} / \partial b_k = \partial \mathcal{L} / \partial u_k$，只要偏置导数非零，两式相除即在零误差解析闭式下直接算出原始输入 $x = (\nabla_{W_{k,:}} \mathcal{L})^\top / (\partial \mathcal{L} / \partial b_k)$。对于多层深度网络，诚实但好奇（Honest-but-Curious，指严格遵守协议步骤却暗中记录分析全部报文以窥探隐私的半诚实对手）的服务器随机初始化虚拟输入与标签 $(\hat{x}, \hat{y})$，通过最小化虚拟梯度与截获真实梯度的距离

$$\mathcal{J}(\hat{x}, \hat{y}) = \left\|\nabla_\theta \mathcal{L}(\hat{x}, \hat{y}; \theta) - g_{\text{true}}\right\|_2^2$$

利用二阶梯度优化迭代更新虚拟输入。短短数百步迭代后，随机噪点即可收敛还原为像素级清晰的本地医学影像或词元级完整的私密对话原文。

## 差分隐私理论与 DP-SGD 训练核算

要从数学根源上保证训练产出的模型权重及一切下游推理输出绝不过度依赖任何单条个体记录，必须引入 Cynthia Dwork 等人于 2006 年创立的差分隐私（Differential Privacy，简称 DP，一种通过随机化机制约束增删单条记录对输出分布最大影响的可证明隐私理论）[^9110-8]。称两个数据集 $D$ 与 $D'$ 为相邻数据集（记作 $|D \triangle D'| = 1$），当且仅当两者恰好相差一条个体记录（在用户级联邦学习中对应单个用户的全部本地数据）。若随机化算法 $\mathcal{M}$ 对任意相邻数据集 $D, D'$ 及任意可测输出集合 $S \subseteq \text{Range}(\mathcal{M})$ 恒满足

$$\Pr[\mathcal{M}(D) \in S] \le e^\epsilon \cdot \Pr[\mathcal{M}(D') \in S] + \delta$$

则称 $\mathcal{M}$ 满足 $(\epsilon, \delta)$-差分隐私。其中隐私预算 $\epsilon > 0$ 从对数似然比尺度限定了单条记录存在与否对任意输出概率的最大撬动倍率 $e^\epsilon$，当 $\epsilon$ 处于较小区间（如 0.5 至 2.0）时，即便拥有无限算力与其余全部背景记录的最强对手，其成员推理优势度上界也被严格压制。松弛失败概率上界 $\delta \ge 0$ 必须严格远小于数据集样本数的倒数 $1 / N$（例如十万样本集上取 $\delta = 10^{-5}$ 或 $10^{-6}$），因为若允许 $\delta \ge 1 / N$，一个以 $1 / N$ 概率直接明文泄露一条记录的危险算法也能平凡满足定义。差分隐私具备两项极为关键的工程性质：一是后处理不变性（Post-Processing Immunity），只要产出权重满足 $(\epsilon, \delta)$-差分隐私，此后在不重新触碰原始私有数据的前提下，无论外部对模型施加多少次推理、量化或反演，隐私边界永不退化；二是可组合性（Composition），允许精确追踪多步迭代查询的累积隐私消耗。

![差分隐私随机梯度下降（DP-SGD）的四步单次迭代流程，以及瑞利差分隐私矩会计与显存优化要点。](fig/dpsgd_pipeline.svg){width=94%}

将差分隐私落地到深度神经网络迭代训练的标准算法，是 Martin Abadi 等人于 2016 年提出的差分隐私随机梯度下降（Differentially Private Stochastic Gradient Descent，简称 DP-SGD）[^9110-9]。高斯机制要求注入噪声标准差正比于函数在相邻数据集上的二范数全局敏感度 $\Delta_2 f = \max_{|D \triangle D'|=1} \|f(D) - f(D')\|_2$，而神经网络单条异常样本的原始梯度模长在数学上无先验上界。为此，如上图所示，DP-SGD 在每步泊松子采样（以采样率 $q = B / N$ 抽取期望大小为 $B$ 的微批次 $\mathcal{B}_t$）后植入两个核心算子。

第一项算子是逐样本梯度二范数裁剪（Per-Sample Gradient $\ell_2$ Clipping）。系统必须独立计算微批内每条样本的梯度向量 $g_i$，并按预设正阈值 $C$ 逐条裁剪

$$\tilde{g}_i = \frac{g_i}{\max\!\left(1,\, \frac{\|g_i\|_2}{C}\right)}$$

由此确保任意单条样本对梯度总和 $S(\mathcal{B}_t) = \sum_{i \in \mathcal{B}_t} \tilde{g}_i$ 的最大二范数贡献严格封顶在 $\Delta_2 \le C$。工程实现中严禁将其误写成常规训练中防梯度爆炸的“先求批平均再整体裁剪”。若批次已有 32 条正常梯度 $[+1.0, 0.0]$，加入单条 $[-1000.0, 0.0]$ 的异常记录后，未裁剪批均值立即被单条样本拉反方向至 $[-29.33, 0.0]$，即使随后按 $C = 1.0$ 裁剪批均值，换算回总和尺度的改变量仍高达 $65 C$，敏感度随批大小失控，按 $C$ 校准的噪声完全失效。

第二项算子是在裁剪总和上注入协方差为 $\sigma^2 C^2 I_d$ 的各向同性高斯噪声后再取批平均更新参数

$$\hat{g}_t = \frac{1}{B}\left(\sum_{i \in \mathcal{B}_t} \tilde{g}_i + \mathcal{N}\!\left(0,\, \sigma^2 C^2 I_d\right)\right), \qquad \theta_{t+1} = \theta_t - \eta_t \hat{g}_t$$

有效信号随批大小 $B$ 线性增长，等效参数更新噪声标准差降为 $\sigma C / B$，故增大逻辑批大小是提升 DP-SGD 精度的关键。对于 $T$ 步迭代的累积预算，朴素线性组合会令上界迅速爆炸；Abadi 等人创立的矩会计师（后规范为基于 $\alpha > 1$ 阶散度的瑞利差分隐私 Rényi Differential Privacy，简称 RDP）结合泊松子采样隐私放大定律，累加单步子采样高斯 RDP 散度 $\rho(\alpha)$ 并求解 $\min_{\alpha \ge 2}(T \cdot \rho(\alpha) + \ln(1/\delta) / (\alpha - 1))$，将累积预算渐近压低至 $O(q \sqrt{T \ln(1/\delta)} / \sigma)$，比朴素组合紧致一至两个数量级。下面的 `clip_per_sample_grad` 与 `dp_sgd_step` 函数演示了单步核心算子。

```python
def clip_per_sample_grad(grad: list[float], clip_norm: float) -> list[float]:
    """对单条样本梯度向量执行 L2 范数裁剪，确保单样本最大敏感度严格有界。"""
    norm = _l2_norm(grad)
    scale = max(1.0, norm / clip_norm)
    return [v / scale for v in grad]


def dp_sgd_step(
    per_sample_grads: list[list[float]],
    clip_norm: float,
    noise_multiplier: float,
    rng: random.Random,
) -> list[float]:
    """执行一步标准 DP-SGD 更新计算，依次完成逐样本裁剪、求和加校准高斯噪声与批平均。"""
    if not per_sample_grads or clip_norm <= 0.0 or noise_multiplier < 0.0:
        raise ValueError("梯度批次非空且裁剪阈值须为正数")
    batch_size = len(per_sample_grads)
    dim = len(per_sample_grads[0])
    clipped_sum = [0.0] * dim
    for g in per_sample_grads:
        cg = clip_per_sample_grad(g, clip_norm)
        for d in range(dim):
            clipped_sum[d] += cg[d]
    noise_std = noise_multiplier * clip_norm
    return [(clipped_sum[d] + rng.gauss(0.0, noise_std)) / batch_size for d in range(dim)]
```

以贴近医疗联盟合规微调的配置定量核算：总病历数 $N = 100{,}000$，逻辑批大小 $B = 1{,}000$（泊松子采样率 $q = 0.01$），$\delta = 10^{-5} < 1 / N$，训练 10 轮共 $T = 1{,}000$ 步，裁剪阈值 $C = 1.0$，模型参数量 $P = 1.0 \times 10^8$（FP32 单参数占 4 B）。经精确整数阶 RDP 会计（`account_dpsgd_epsilon`）核算：噪声乘子 $\sigma = 0.8$ 时最优阶数 $\alpha = 5$，累积预算 $\epsilon \approx 4.35$，等效更新噪声标准差 $8.0 \times 10^{-4}$；提高至 $\sigma = 1.2$ 时最优阶数 $\alpha = 12$，预算收紧至强隐私区间 $\epsilon \approx 1.77$（单条病历最大概率倍率不超过 $e^{1.77} \approx 5.87$）；进一步加严至 $\sigma = 2.0$ 时最优阶数 $\alpha = 27$，预算降至 $\epsilon \approx 0.86$，但噪声方差扩大至 $\sigma = 0.8$ 时的 6.25 倍，长尾精度随之受损。由于高维噪声随参数量放大，工业界黄金实践通常先在公开脱敏语料上执行常规预训练获取通用表征，再结合低秩适配（Low-Rank Adaptation，简称 LoRA，仅训练极小比例低秩旁路矩阵以压缩可训练参数维度）在私有敏感语料上启用 DP-SGD 微调。

在 GPU 显存开销方面，单卡物理微批次取 $b = 64$ 时，常规训练将 64 条样本梯度直接累加进同一块张量，FP32 梯度缓冲仅占 $1.0 \times 10^8 \times 4\text{ B} \approx 381.47\text{ MiB}$。若朴素实现 DP-SGD 并显式实例化 64 份独立逐样本权重梯度以计算各自二范数，仅梯度显存便膨胀 64 倍至约 23.84 GiB 而极易触发显存溢出。现代隐私训练引擎广泛采用幽灵裁剪（Ghost Clipping）技术，直接利用前向激活向量二范数与反向输出梯度向量二范数的乘积算出每条样本的精确梯度范数，再通过加权缩放矩阵乘直接累积裁剪后总和，以约两至三成额外计算开销将显存重新压回百兆字节量级。

## 联邦学习安全聚合与密码学隐私计算权衡

当多所医院、金融机构或大量个人终端需要联合训练模型且严禁明文汇总原始数据时，联邦学习（Federated Learning，一种由各参与方在本地执行多轮训练后仅上传参数更新量、由中心节点汇总平均的分布式范式，经典算法为联邦平均 FedAvg）成为基础协同框架。然而前文剖析的梯度反演攻击表明，直接明文上传单端梯度毫无隐私保护效力。为此，Keith Bonawitz 等人于 2017 年提出面向高维向量的密码学安全聚合协议（Secure Aggregation，简称 SecAgg）[^9110-10]，确保中心聚合服务器除全组总和外无法获知任何单个参与方的真实梯度。

![联邦学习成对随机掩码安全聚合的单端隐藏与求和抵消原理，以及 SecAgg、MPC、FHE 与 GPU TEE 四类隐私计算范式的工程权衡。](fig/crypto_ppml_tradeoff.svg){width=94%}

如上图上半部所示，设 $n$ 个客户端已将本地梯度量化为模大整数 $M = 2^{32}$ 环 $\mathbb{Z}_M^d$ 上的整数向量 $g_i$。每轮聚合前，任意一对客户端 $(i, j)$（设 $i < j$）借由第 9.1.4 节的椭圆曲线迪菲-赫尔曼密钥协商协议建立仅双方知晓的成对共享秘密种子 $s_{i,j}$，再各自输入密码学安全伪随机数发生器（PRG）结合当前轮次号扩展为同维度伪随机掩码向量 $r_{i,j} = \text{PRG}(s_{i,j}, \text{round}) \in \mathbb{Z}_M^d$，从而避免在网络中传输巨型掩码。上传报文时，编号较小方加上该掩码，编号较大方严格减去同一掩码：

$$y_i = \left(g_i + \sum_{j > i} r_{i,j} - \sum_{j < i} r_{j,i}\right) \bmod M$$

在好奇的聚合服务器看来，任一单份报文 $y_i$ 都被多层未知伪随机一次性掩码彻底覆盖，在计算意义上与均匀噪声不可区分，梯度反演攻击无从下手。当服务器将全部 $n$ 份报文逐维相加取模 $M$ 时，每对正负掩码 $+r_{i,j}$ 与 $-r_{i,j}$ 精确抵消为零，无需解密即无损还原总和 $\sum_{i=0}^{n-1} y_i \equiv \sum_{i=0}^{n-1} g_i \pmod M$。为应对部分设备中途掉线导致的掩码缺失，完整协议辅以门限秘密共享（Shamir Secret Sharing），令客户端预先将密钥分片托管给同伴，确认掉线后由存活多数派恢复其掩码，并叠加双重自掩码防止服务器串通套取在线客户端梯度。下面的 `secagg_pairwise_sum` 核心片段展示了这一抵消过程。

```python
    for i in range(n):
        yi = [v % MOD32 for v in client_vectors[i]]
        for j in range(n):
            if i == j:
                continue
            pair = (min(i, j), max(i, j))
            rij = _prg_mask_vec(pairwise_seeds[pair], round_id, dim)
            sign = 1 if i < j else -1
            yi = [(yi[d] + sign * rij[d]) % MOD32 for d in range(dim)]
        masked_uploads.append(yi)

    agg_masked = [sum(masked_uploads[i][d] for i in range(n)) % MOD32 for d in range(dim)]
    agg_plain = [sum(client_vectors[i][d] for i in range(n)) % MOD32 for d in range(dim)]
```

需要清醒认识的是，安全聚合仅保护训练传输途中的单客户端明文梯度，无法阻止聚合完成后对外发布的全局权重 $\theta_T$ 记忆特定个体样本并遭受成员推理或数据提取攻击。因此生产级联邦学习体系通常将密码学安全聚合与用户级差分隐私（DP-SGD 或分布式离散高斯加噪）叠合部署，分别封堵传输期单端窥探与发布期输出推理两类通道。

放眼隐私保护机器学习（Privacy-Preserving Machine Learning，简称 PPML）谱系，工程架构常在多方密码学计算、密文计算与硬件机密计算间权衡（见上图下半部）。安全多方计算（Secure Multi-Party Computation，简称 MPC，多方借秘密分享或混淆电路联合求值而不暴露私有输入）可同时隐藏权重与输入，矩阵乘开销可控，但 ReLU、Softmax 等非线性层会诱发高频多轮通信，广域网延迟成为主要瓶颈。全同态加密（Fully Homomorphic Encryption，简称 FHE，支持直接在密文上做加乘运算且解密等同明文计算）具备单轮非交互密文推理优势，适合高敏感低频查询，但密文膨胀、多项式近似与抑噪自举（Bootstrapping）带来 $10^3$ 至 $10^5$ 倍算力开销，尚难支撑大模型在线生成。依托第 9.1.6 节可信执行环境（TEE）的机密 GPU 方案通过片上显存加密与远程证明隔离宿主机与云运维方，吞吐接近原生，代价在于信任根落在芯片硅片与微码固件之上，仍须持续防范微结构与访存侧信道。

至此，第 9.1 节从信任边界与内存模型出发，经由权限沙箱、密码学协议、硬件微结构隔离、容错纠错与形式化验证，最终收束于现代人工智能系统的安全与隐私防线。无论计算形态如何演进，稳固系统的核心始终在于严守最小可信计算基、隔离控制与不可信数据，并以可证明的密码学与统计学边界守护机密资产。

[^9110-1]: Ian J. Goodfellow、Jonathon Shlens 与 Christian Szegedy 在 2015 年《ICLR》发表《Explaining and Harnessing Adversarial Examples》，阐明深度神经网络对对抗样本的脆弱性主要源自高维内积对梯度对齐微扰的线性相干累加，并提出快速梯度符号法（FGSM）与对抗训练框架。

[^9110-2]: Andy Zou、Zifan Wang、Nicholas Carlini、Milad Nasr、J. Zico Kolter 与 Matt Fredrikson 于 2023 年发表《Universal and Transferable Adversarial Attacks on Aligned Language Models》（arXiv:2307.15043），提出针对离散词元空间的贪心坐标梯度（GCG）对抗后缀搜索，并证实其跨闭源商业大模型的黑盒迁移能力。

[^9110-3]: Kai Greshake、Sahar Abdelnabi、Shailesh Mishra、Christoph Endres、Thorsten Holz 与 Mario Fritz 在 2023 年《ACM AISec》发表《Not What You've Signed Up For: Compromising Real-World LLM-Integrated Applications with Indirect Prompt Injection》，系统界定间接提示注入威胁模型与智能体窃密杀伤链。

[^9110-4]: Edoardo Debenedetti、Ilia Shumailov、Tianqi Fan 等人于 2025 年发表《Defeating Prompt Injections by Design》（arXiv:2503.18813），提出 CaMeL 安全智能体架构，通过特权规划器、受限阅读器与基于能力凭证的信息流污点追踪从设计层面防御提示注入。

[^9110-5]: Reza Shokri、Marco Stronati、Congzheng Song 与 Vitaly Shmatikov 在 2017 年《IEEE S&P》发表《Membership Inference Attacks Against Machine Learning Models》，首次系统确立针对黑盒机器学习模型的成员推理攻击与影子模型评估框架。

[^9110-6]: Nicholas Carlini、Florian Tramèr、Eric Wallace 等人在 2021 年《USENIX Security Symposium》发表《Extracting Training Data from Large Language Models》，实证自回归语言模型的逐字记忆并通过前缀采样结合困惑度比值排序提取真实私密训练语料。

[^9110-7]: Ligeng Zhu、Zhijian Liu 与 Song Han 在 2019 年《NeurIPS》发表《Deep Leakage from Gradients》，证明在分布式或联邦协作训练中仅凭单节点明文参数梯度即可通过梯度匹配优化重构本地私密图像与文本。

[^9110-8]: Cynthia Dwork、Frank McSherry、Kobbi Nissim 与 Adam Smith 在 2006 年《TCC》发表《Calibrating Noise to Sensitivity in Private Data Analysis》，正式创立 $(\epsilon, \delta)$-差分隐私数学定义、全局敏感度校准加噪原理与后处理不变性理论基石。

[^9110-9]: Martin Abadi、Andy Chu、Ian Goodfellow、H. Brendan McMahan、Ilya Mironov、Kunal Talwar 与 Li Zhang 在 2016 年《ACM CCS》发表《Deep Learning with Differential Privacy》，提出包含逐样本梯度裁剪、校准高斯噪声与矩会计师的 DP-SGD 深度学习隐私训练算法。

[^9110-10]: Keith Bonawitz、Vladimir Ivanov、Ben Kreuter 等人在 2017 年《ACM CCS》发表《Practical Secure Aggregation for Privacy-Preserving Machine Learning》，提出基于成对共享种子伪随机掩码相消与门限秘密共享抗掉线的联邦学习安全聚合协议。

## 参考来源

| 来源类型 | 文献、标准或课程章节 | 核心技术内容与核实要点 |
| --- | --- | --- |
| 对抗鲁棒性 | Ian J. Goodfellow, Jonathon Shlens, Christian Szegedy，《Explaining and Harnessing Adversarial Examples》，ICLR，2015 年；Aleksander Madry 等，《Towards Deep Learning Models Resistant to Adversarial Attacks》，ICLR，2018 年 | 高维线性内积对梯度符号微扰的相干累加解释、单步快速梯度符号法（FGSM）、多步投影梯度下降（PGD）与对抗训练基准 |
| 大模型越狱 | Andy Zou, Zifan Wang, Nicholas Carlini, Milad Nasr, J. Zico Kolter, Matt Fredrikson，《Universal and Transferable Adversarial Attacks on Aligned Language Models》，arXiv:2307.15043，2023 年 | 离散词元空间贪心坐标梯度（GCG）白盒对抗后缀搜索、表层安全对齐绕过机理以及跨闭源商业大模型的黑盒迁移现象 |
| 提示注入威胁 | Kai Greshake, Sahar Abdelnabi, Shailesh Mishra, Christoph Endres, Thorsten Holz, Mario Fritz，《Not What You've Signed Up For: Compromising Real-World LLM-Integrated Applications with Indirect Prompt Injection》，ACM AISec，2023 年 | 间接提示注入威胁模型、单一词元通道指令数据混同根源、智能体困惑的代理人越权调用与 Markdown 外链零点击窃密 |
| 智能体防御 | Edoardo Debenedetti, Ilia Shumailov, Tianqi Fan 等，《Defeating Prompt Injections by Design》（CaMeL），arXiv:2503.18813，2025 年 | 特权控制流规划器与受限无工具数据阅读器双层隔离、基于能力凭证的外部确定性仲裁以及显式信息流污点追踪架构 |
| 模型隐私攻击 | Reza Shokri, Marco Stronati, Congzheng Song, Vitaly Shmatikov，《Membership Inference Attacks Against Machine Learning Models》，IEEE S&P，2017 年；Nicholas Carlini 等，《Extracting Training Data from Large Language Models》，USENIX Security，2021 年 | 黑盒成员推理攻击与影子模型损失分布分离、大语言模型逐字记忆成因以及前缀采样结合困惑度比值重排序的数据提取方法 |
| 梯度泄露与安全聚合 | Ligeng Zhu, Zhijian Liu, Song Han，《Deep Leakage from Gradients》，NeurIPS，2019 年；Keith Bonawitz 等，《Practical Secure Aggregation for Privacy-Preserving Machine Learning》，ACM CCS，2017 年 | 明文参数梯度匹配优化反演重构本地私密样本、联邦学习成对共享种子伪随机掩码模运算抵消与门限秘密共享抗掉线机制 |
| 差分隐私训练 | Cynthia Dwork, Frank McSherry, Kobbi Nissim, Adam Smith，《Calibrating Noise to Sensitivity in Private Data Analysis》，TCC，2006 年；Martin Abadi 等，《Deep Learning with Differential Privacy》，ACM CCS，2016 年 | $(\epsilon, \delta)$-差分隐私定义、后处理不变性与可组合性、DP-SGD 逐样本梯度二范数裁剪、校准高斯噪声与子采样矩会计隐私预算核算 |
