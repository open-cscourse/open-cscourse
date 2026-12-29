# 强化学习训练系统

预训练与监督微调系统从头至尾运行在同构的单程序多数据（single program, multiple data，简称 SPMD）模式下，所有加速器执行相同的稠密或稀疏矩阵乘法，单步词元数与张量形状在启动前就已确定。大模型后训练强化学习打破了这种同构假设，把一套面向低延迟解码的推理服务引擎、一套高并发的工具验证沙箱以及一套面向高算力吞吐的分布式反向传播训练器绑进了同一个单步反馈循环。在 Moonshot Kimi K2 等公开的大规模生产运行中，逐词元生成的采样阶段占去每轮迭代墙钟时间的 63% 至 87%，学术界针对推理强化学习测得的比例最高也达到 85%[^819-tlt]。与此同时，后训练在前沿模型研发中的算力权重持续攀升，DeepSeek-R1 时期强化学习算力约占预训练的 5%，到 DeepSeek-V3.2 已超过预训练的 10%，部分前沿推理模型的强化学习算力甚至追平预训练规模。单步闭环的端到端速度取决于整条链路中最慢的组件，大规模强化学习在系统瓶颈上首先表现为推理吞吐与异构编排问题。

## 三阶段异构闭环与同卡分离部署权衡

强化学习后训练的每一次迭代都由三个硬件负载特征截然不同的阶段串接而成。第一阶段是自回归采样生成（autoregressive rollout generation），推理引擎（如 vLLM、SGLang 或 TensorRT-LLM）根据提示词批次逐个生成后续词元；每次生成都要把历史上下文对应的键值缓存（key-value cache，简称 KV 缓存，用于暂存注意力层已算出的历史键值向量以免重复计算）从高带宽显存（high bandwidth memory，简称 HBM）完整读入计算单元，硬件受限于访存带宽，且同一批次内不同样本的输出长度经常相差十倍以上。第二阶段是验证与奖励打分，在可验证奖励强化学习（reinforcement learning with verifiable rewards，简称 RLVR，利用确定性规则或测试用例直接产出客观奖励信号）中由数学符号校验器或代码单元测试沙箱判分，在开放对话任务中则交由独立的奖励模型（reward model）或裁判模型前向打分。第三阶段是策略前反向参数更新，分布式训练引擎（如 Megatron-Core 或全分片数据并行（fully sharded data parallel，简称 FSDP，把模型参数、梯度与优化器状态切分到所有数据并行卡上以消除冗余显存副本））收集打分后的轨迹，打包成大批量稠密序列执行前向重算、反向传播与优化器更新，硬件处于典型的算力受限状态，随后将更新后的权重回传给采样引擎开启下一轮循环。

![强化学习后训练三阶段异构闭环与 72B 模型在 PPO 和 GRPO 下的静态显存账本对比](fig/rl_loop_roles.svg)

这张异构数据流图内部最多驻留四个模型角色，显存账本直接决定了集群规模下限。在经典的近端策略优化（proximal policy optimization，简称 PPO，通过裁剪新旧策略概率比值限制单步更新幅度的策略梯度算法）中，策略演员模型（Actor）与价值评论家模型（Critic）都需要做反向传播与参数更新；在脑浮点 16 位（brain floating point 16，简称 BF16）混合精度与 Adam 优化器下，每个可训练参数需要 2 字节权重、2 字节梯度以及 12 字节单精度（floating point 32，简称 FP32）主权重与动量方差状态，合计 16 字节。此外，为了计算防止策略偏离过远的散度惩罚（Kullback-Leibler divergence，简称 KL 散度，衡量当前策略输出分布相对于初始参考分布偏移程度的统计指标），系统还要常驻一份只做前向传播的冻结参考模型（Reference，每参数 2 字节），再加上推理引擎持有的采样模型权重（Rollout，每参数 2 字节）及其动态增长的 KV 缓存。以 72B 参数规模的模型为例，单是 Actor 与 Critic 两个可训练角色就要占据 $2 \times 1072.9 = 2145.8$ GiB 静态显存，算上 Reference、Rollout 权重与 320 GiB 的 KV 缓存后，总静态显存需求高达 2734.0 GiB。组相对策略优化（group relative policy optimization，简称 GRPO，对同一提示词采样一组 $G$ 条回答并用组内奖励均值与标准差直接归一化优势值的无价值网络算法）省去了整套 Critic 网络，把 72B 模型的静态显存账本直接降到 1661.1 GiB，降幅接近 39.2%，代价是每个提示词需要多生成 $G$ 倍的采样序列，将压力进一步推向采样阶段。

围绕采样引擎与训练器如何在物理集群上放置，工业界演化出两条截然不同的架构路线。第一条路线是同卡时分复用部署（colocated deployment，又称混合引擎），让推理引擎与训练器共享同一批 GPU，在时间轴上轮流执掌显存。采样阶段训练器的优化器状态睡眠卸载至主机内存，腾出全部 HBM 供推理引擎存放 KV 缓存与计算图；采样屏障一结束，推理引擎主动释放 KV 缓存与通信缓冲区，在显存内原地重排权重并唤醒训练器执行反向传播。同卡部署让集群所有计算卡同时参与采样或训练，省出来的显存切分度能够装下更大的模型，且天然契合严格同步的同策略（on-policy，要求用于更新梯度的数据必须由当前最新那版策略参数采样产生）训练，NVIDIA Nemotron Nano v3 以及 GLM-4.5 的数学代码推理强化学习均采用这一形态。同卡部署的短板同样鲜明：每步迭代都要付出数秒的显存睡眠交接开销，单条超长采样样本会拖住整个集群空转等待，且推理侧一旦需要扩容就必须连带训练侧成比例扩充。

![同卡时分复用部署的同步等待切换时间线与分离式一拍有界陈旧异步流水的重叠执行对比](fig/colocated_vs_disagg.svg)

第二条路线是分离式部署（disaggregated deployment），将集群切分为独立的采样卡池与训练卡池，借助远程直接内存访问（remote direct memory access，简称 RDMA，绕过操作系统内核在多机网卡与显存之间直接高速读写数据的网络技术）在步间推送更新后的参数。GLM-4.5 在采样交互极慢的多轮智能体强化学习中即转向分离式部署。物理隔离打开了跨步流水重叠的空间：只要算法容忍受控的异策略（off-policy，训练所用的轨迹由较早一个或数个历史版本的策略采样生成）程度，系统便能提前把未来 $N$ 步的提示词推入采样队列，甚至支持在途权重更新（inflight weight update，在一条长轨迹尚未生成完毕的中途无缝热替换底层模型权重），让采样池跨步连续拉取新请求而无需在每步末尾停机等待同步屏障。下面的离散事件模拟代码定量对比了同卡同步模式与分离式一拍有界陈旧流水的墙钟耗时及有效设备利用率。

```python
def simulate_deployment_modes(
    worker_rollout_s: list[float],
    full_cluster_train_s: float,
    switch_s: float,
    rdma_sync_s: float,
    rollout_gpu_ratio: float = 0.70,
    steps: int = 8,
) -> dict[str, float]:
    """对比同卡时分同步部署与分离式有界陈旧异步流水的吞吐及设备有效利用率。"""
    n_workers = len(worker_rollout_s)
    max_roll = max(worker_rollout_s)
    mean_roll = sum(worker_rollout_s) / n_workers

    # 同卡时分复用：每步同步等待最慢采样完成，经显存睡眠切换后执行全集群训练
    coloc_step_s = max_roll + switch_s + full_cluster_train_s
    coloc_total_s = steps * coloc_step_s
    coloc_busy = (mean_roll + full_cluster_train_s) / coloc_step_s

    # 分离式异步流水：采样池跨步连续拉取提示词消除同步屏障，与训练池并行重叠
    roll_stage_s = mean_roll / rollout_gpu_ratio
    train_stage_s = full_cluster_train_s / (1.0 - rollout_gpu_ratio)
    pipe_stage_s = max(roll_stage_s, train_stage_s) + rdma_sync_s
    disagg_total_s = (
        roll_stage_s + rdma_sync_s + (steps - 1) * pipe_stage_s + train_stage_s
    )
    disagg_busy = (steps * (mean_roll + full_cluster_train_s)) / disagg_total_s

    return {
        "coloc_total_s": round(coloc_total_s, 1),
        "disagg_total_s": round(disagg_total_s, 1),
        "speedup": round(coloc_total_s / disagg_total_s, 2),
        "coloc_busy_ratio": round(coloc_busy, 3),
        "disagg_busy_ratio": round(disagg_busy, 3),
    }
```

当单步 8 个采样工作进程的平均有效耗时为 35.0 s、最慢长尾样本达 92.0 s、全集群训练耗时 15.0 s、同卡显存交接耗时 8.0 s 时，同卡同步模式完成 8 步需要 920.0 s，集群有效忙碌比例仅有 43.5%。改用分离式一拍流水并将采样池与训练池按 7:3 划定算力后，两池单拍耗时恰好在 50.0 s 附近对齐，加上每拍 2.0 s 的 RDMA 流式权重广播，8 步总耗时降至 466.0 s，在相同总卡数下取得 1.97 倍端到端加速，设备忙碌比例升至 85.8%。分离式部署的工程难点在于两池卡数配比必须随任务动态序列长度变化保持平衡，一旦配比偏离（例如误配为 4:6），快池就会周期性空等慢池。同时，异步强化学习中的版本滞后（staleness）与传统参数服务器里的陈旧梯度有本质差别：这里陈旧的对象是生成轨迹的行为策略本身。AReaL 系统通过计算行为策略与近期策略的距离重新加权并锚定近期策略做裁剪，在 1.5B 模型上把滞后控制在 8 个版本以内时仍能保持与完全同步基线一致的 42.0 分，而未加目标修正的朴素 PPO 在滞后 4 步时得分就跌至 23.3[^819-areal]。即便如此，一线大模型团队在超大规模生产中依然高度看重收敛稳定性，宁可主动让渡部分模型算力利用率（model FLOPs utilization，简称 MFU，衡量实际有效浮点运算吞吐占硬件理论峰值比例的效率指标），也倾向于采用严格同步或滞后仅为一拍的有界异步流水。

## 长思维链采样木桶效应与无损加速

把剖析镜头推进到占据整步时间七成以上的采样阶段内部，最棘手的性能悬崖来自长思维链推理引发的木桶效应。在数学证明与复杂代码修复任务中，简单提示词只需数百个词元即可收尾，碰到难题需要反复自我反思与回溯的轨迹则会一直延伸到数万词元。Moonshot 生产集群的实测轨迹显示，批次内最后 10% 的超长请求消耗了高达一半的采样墙钟时间；在同步屏障约束下，早已写完短回答的其余 80% 至 90% 推理实例只能空转等待那几条慢样本落笔。倘若为了提速而在异步队列里直接收集先写完的样本凑批训练，批次数据又会系统性地偏向短回答，导致模型迅速丧失深度长链推理能力。

![朴素同步屏障下的长尾空转气泡与动态队列加跨轮截断续写消除空闲等待的对比](fig/long_tail_mitigation.svg)

消除长尾气泡的第一层系统手段是动态负载均衡与异构推理工作者。调度器放弃静态绑定提示词的做法，一旦某个推理实例提前清空手头队列，便将繁忙实例上排队乃至正在解码的长请求连同其分页 KV 缓存一并在线迁移过去。在此基础上，集群可以进一步为不同推理实例配置异构的张量并行（tensor parallelism，简称 TP，把单层权重矩阵沿行或列切分到多张卡上协同完成单次矩阵乘法的并行方式）切分度：大部分实例采用较小的并行度（如 TP2）承接海量短请求以维持高总吞吐，另辟少量高并行度实例（如 TP8）利用多卡聚合显存带宽降低单词元解码延迟，专门承接运行途中被识别并迁移过来的超长请求。

第二层更彻底的机制是跨轮截断续写（partial rollout）[^819-kimi]。系统为每轮采样设定固定的单词元生成预算 $B_{\text{step}}$，任何在预算耗尽时仍未输出结束符的长样本都会在当前位置暂停，将其已生成的前缀与 KV 状态存入跨轮留存队列，留待下一轮迭代继续向下续写，从而既砍掉了拖慢整步的木桶长尾，又把完整的长回答保留在训练分布之中。下面的函数模拟了引入单步词元预算与跨轮留存队列前后的采样器利用率及长样本留存比例。

```python
def simulate_partial_rollout(
    prompt_lengths: list[int],
    budget_tokens: int,
    num_workers: int,
    steps: int,
) -> dict[str, float]:
    """对比朴素同步批次屏障与动态队列加跨轮截断续写（partial rollout）的采样效率。"""
    sync_done = 0
    sync_useful = 0
    sync_capacity = 0
    idx = 0
    for _ in range(steps):
        batch = [
            prompt_lengths[(idx + w) % len(prompt_lengths)]
            for w in range(num_workers)
        ]
        idx += num_workers
        wall = max(batch)
        sync_useful += sum(batch)
        sync_capacity += wall * num_workers
        sync_done += num_workers

    # 跨轮截断续写：设单步词元预算，空闲实例立即补入新请求，超预算长样本留存下轮续写
    carry: list[tuple[int, int, int]] = []
    cursor = 0
    part_useful = 0
    part_done: list[tuple[int, int]] = []
    for _ in range(steps):
        next_carry: list[tuple[int, int, int]] = []
        for _w in range(num_workers):
            rem_budget = budget_tokens
            while rem_budget > 0:
                if carry:
                    rem_tok, orig_len, ver_cnt = carry.pop(0)
                else:
                    orig_len = prompt_lengths[cursor % len(prompt_lengths)]
                    cursor += 1
                    rem_tok, ver_cnt = orig_len, 0
                run = min(rem_budget, rem_tok)
                rem_budget -= run
                rem_tok -= run
                part_useful += run
                if rem_tok == 0:
                    part_done.append((orig_len, ver_cnt + 1))
                else:
                    next_carry.append((rem_tok, orig_len, ver_cnt + 1))
        carry.extend(next_carry)

    part_capacity = steps * budget_tokens * num_workers
    long_thresh = sorted(prompt_lengths)[int(0.85 * len(prompt_lengths))]
    long_share = sum(1 for L, _ in part_done if L >= long_thresh) / max(len(part_done), 1)
    avg_versions = sum(v for _, v in part_done) / max(len(part_done), 1)
    return {
        "sync_util": round(sync_useful / sync_capacity, 3),
        "partial_util": round(part_useful / part_capacity, 3),
        "sync_completed": sync_done,
        "partial_completed": len(part_done),
        "long_answer_share": round(long_share, 3),
        "avg_policy_versions": round(avg_versions, 2),
    }
```

在包含 10% 超长 9600 词元样本的输入分布下，朴素同步屏障导致采样有效利用率跌至 26.9%，6 步仅产出 48 条完整轨迹；启用单步 2400 词元预算的动态补位与跨轮续写后，预算槽位有效利用率恢复至 100%，产出增至 61 条且超长回答占比稳定在 11.5%。Kimi k1.5 与 DeepSeek-V4 均在生产中采用了这一设计。跨轮续写引入的代价同样体现在输出指标中：平均每条完结样本跨越了 1.49 个策略权重版本，一条 9600 词元的轨迹可能由前后四版略有差异的权重分段拼成，必须在后续损失计算中配合有界滞后重要性修正。

第三层采样提速来自数学上严格无损的解码算法。在普通在线推理服务中，有损低比特量化或稀疏注意力剪枝常被用来换取延迟下降；一旦放进强化学习闭环，任何未经训练侧对齐的有损近似都会扭曲采样概率分布 $\pi_{\text{rollout}}$，进而污染策略梯度方向。推测解码（speculative decoding，先由轻量草稿模型快速连猜多个候选词元，再由目标大模型在一次前向并行验证中按拒绝采样准则决定接受长度的精确解码机制）能够在保证最终输出分布与目标大模型逐位等价的前提下摊薄访存带宽瓶颈。针对强化学习中目标策略每步都在演化的特点，TLT 系统利用采样尾段空闲出来的 GPU 周期在线微调草稿模型，使其始终紧跟最新策略分布，在 veRL 框架上实现了 1.7 至 2.1 倍的无损采样加速[^819-tlt]。

## 权重高速重同步与训练推理数值对齐

无论采用同卡睡眠切换还是分离式跨池推送，每当训练器完成一步优化器更新，系统都面临权重重同步（weight resynchronization，又称权重重分片）这一高频数据重排关口。训练器通常沿着数据并行、TP、流水线并行（pipeline parallelism，简称 PP，将模型不同层分段放置到多组设备上按微批次接力流水的并行方式）以及专家并行（expert parallelism，简称 EP，将不同专家子网络分散驻留到不同设备上的并行方式）做多维复合切分；推理引擎则普遍只采用高带宽域内的纯 TP 加 EP 切分布局。早期粗糙实现把新权重先写出到共享文件系统，或者在某张主卡上汇聚出整份模型再重新广播，面对千亿乃至万亿参数模型时会立即触发显存溢出（out of memory，简称 OOM）或造成数分钟的磁盘阻塞。

![训练侧行分片布局经受限分桶缓冲区向推理侧张量并行列切分布局的零落地流式重同步](fig/weight_resharding.svg)

现代后训练系统通过并行感知的逐桶流式桥接（如 Megatron-Bridge 与 veRL 的三维重分片通道）彻底消除了全量中转副本。系统预先计算训练分片坐标与推理分片坐标的二维子块交集，按例如 256 MiB 的固定显存上限把相邻参数层装入流式通信桶；桶内各训练分片直接在本地切出对应推理 TP 列区间的子块，通过集合通信或 RDMA 点对点通道直发目标推理卡，确认落位后立即复用同一个 256 MiB 桶缓冲处理下一批层。对总重 4096 MiB 的 32 层投影矩阵而言，256 MiB 流式分桶将单卡峰值临时缓冲压缩了 16 倍；Moonshot Kimi 的检查点传输引擎正是凭借跨机 RDMA 流式重排，在 30 秒内即可将 K2 模型的全部 1T 参数推送至整个推理集群。

即便权重完成了逐字节无误的重同步，闭环里仍潜伏着另一处极易引发训练崩溃的陷阱：训练端与推理端的数值不一致（train-inference numerical mismatch）。两端的底层软件栈截然不同：推理侧运行分页注意力、动态连续批处理以及低精度解码核函数（如 GLM-4.5 与 GLM-5 使用 8 位浮点 FP8，Kimi K2 Thinking 使用 4 位整型 INT4，DeepSeek-V4 使用 4 位浮点 FP4）；训练侧则运行序列打包 FlashAttention 与 BF16 大矩阵归约核函数。由于浮点数加法不满足结合律，不同的分块尺寸与归约次序会让同一词元 $a_t$ 在两侧算出的对数概率产生微差 $\delta_t = \log \pi_{\text{train}}(a_t|s_t) - \log \pi_{\text{rollout}}(a_t|s_t)$。在混合专家（mixture of experts，简称 MoE，每层由门控路由器仅为每个词元激活少数几个专家子网络的稀疏架构）模型中，门控分数落在临界点附近的词元甚至会在采样和训练时被路由到完全不同的专家，令单词元概率瞬间跳变。

![推理内核与训练内核的单词元对数概率微差在长思维链上累积导致重要性比指数发散及截断稳定机制](fig/logprob_mismatch.svg)

单词元 $10^{-3}$ 量级的微差看似微不足道，一旦放到数千词元的长思维链序列上计算序列级重要性采样比 $\prod_{t=1}^{T} (\pi_{\text{train}}(a_t|s_t)/\pi_{\text{rollout}}(a_t|s_t)) = \exp(\sum_{t=1}^{T} \delta_t)$，系统性偏置就会被指数放大，把名义上的同策略更新扭曲为方差失控的剧烈梯度冲击。工程治理的第一步是把对数概率误差建立为常驻监控指标，将新旧分布偏差比率经验阈值控制在 1.05 以内，这一指标在实践中多次帮助团队揪出共享词嵌入未同步之类的隐蔽缺陷。随后的修正分两条技术路径协同推进：

第一条路径致力于让两套引擎算得尽可能一致。MiniMax-M1 与 ScaleRL 定位到词表庞大的输出投影头 `lm_head` 在低精度下舍入误差最大，强制将该层与 Softmax 提升至 FP32 计算后，两端对数概率相关系数从 0.987 升至 0.997，ScaleRL 的最终评测得分随之从 0.52 跃升至 0.61[^819-minimax]。针对 MoE 路由漂移，R3 方法记录采样阶段的专家路由掩码并在训练前向时原样重放，把两侧 KL 差异压低约一个数量级；GSPO 改用序列级几何平均重要性比让逐词元路由噪声相互抵消；Nemotron 的 RLVR 配方直接冻结路由器权重。再往下深入到核函数确定性，GLM-5 曾遭遇稀疏注意力索引器中非确定性排序算子引发数步内策略熵骤降的故障，替换为确定性算子并冻结索引器后才恢复平稳；DeepSeek-V4 进一步引入批次无关（batch-invariant）核函数，令归约结果不再随动态批大小改变而漂移；对于启用 INT4 或 FP8 高速采样的系统，Kimi 则在训练侧配套开启对应精度的量化感知训练以弥合分布鸿沟。

第二条路径正视残余的硬件精度差异，在损失函数内建立防护网。截断重要性采样（truncated importance sampling，简称 TIS）为单词元概率比值 $r_t = \pi_{\text{train}}/\pi_{\text{rollout}}$ 设定硬上限；出自 Ring-1T 的 IcePop 策略把偏离信赖区间 $[1-\epsilon, 1+\epsilon]$ 的异常词元梯度权重直接清零；DeepSeek-V3.2 则在训练时重放采样器的核采样候选集掩码，并将整体漂移过大且优势值为负的整条序列成批屏蔽。下面的代码展示了 2048 词元长链在细微系统偏置与偶发路由跳变下的指数发散现象及截断防护效果。

```python
def evaluate_is_stability(
    token_logprob_diffs: list[float],
    tis_cap: float = 1.2,
    icepop_tol: float = 0.15,
) -> dict[str, float]:
    """量化训练与推理对数概率微差在长序列上的指数放大，以及 TIS 和 IcePop 的稳定效果。"""
    seq_log_sum = sum(token_logprob_diffs)
    raw_seq_ratio = math.exp(min(seq_log_sum, 80.0))

    token_ratios = [math.exp(d) for d in token_logprob_diffs]
    tis_ratios = [min(r, tis_cap) for r in token_ratios]
    lo, hi = 1.0 - icepop_tol, 1.0 + icepop_tol
    icepop_ratios = [r if lo <= r <= hi else 0.0 for r in token_ratios]
    kept_fraction = sum(1 for r in icepop_ratios if r > 0.0) / len(token_ratios)

    return {
        "raw_seq_ratio": round(raw_seq_ratio, 2),
        "max_token_ratio": round(max(token_ratios), 4),
        "tis_mean_ratio": round(sum(tis_ratios) / len(tis_ratios), 4),
        "icepop_kept_ratio": round(kept_fraction, 3),
    }
```

当普通词元仅存在 0.0018 的对数概率正向微偏、每 25 个词元出现一次 0.22 的路由精度跳变时，2048 词元累积的未修正序列级重要性比高达 $2.35 \times 10^9$，足以在单步更新内摧毁策略参数；施加 1.2 上限的单词元 TIS 后平均有效比值回落至平稳的 1.0097，而容差为 0.15 的 IcePop 精准剔除了 4% 的路由漂移词元并保留了其余 96% 的正常梯度信号。

## 混合控制器编排与高并发验证沙箱池

当四个模型角色、异构并行布局、异步留存队列与流式重同步汇聚到同一套软件中时，系统的编程模型便浮现出尖锐的结构性矛盾。强化学习顶层算法是一张跨越多模型与多套并行策略的有向无环图（directed acyclic graph，简称 DAG，节点有明确先后依赖且不存在循环回路的计算图），最适合在单个中心进程里顺着逻辑顺序编写；然而每个模型角色内部又是成百上千张卡协同的分布式作业，必须依靠多进程 SPMD 模式才能跑出集合通信的峰值吞吐。早期框架（如作为社区多卡对照基线的早期 OpenRLHF 架构）往往要求开发者在多进程代码里手工穿插角色同步与设备放置逻辑，一旦从带 Critic 的 PPO 切换到无 Critic 的 GRPO 或调整某一方的 TP 度数，通信胶水代码就要成片重写。

![混合控制器架构的单控制流加多计算流解耦编排与高并发安全隔离验证沙箱池](fig/hybrid_controller_sandbox.svg)

HybridFlow（开源实现为 veRL）提出的混合控制器（hybrid-controller）架构解开了这一死结[^819-verl]。系统在顶层设立一个单控制器（single-controller）驱动进程，只用十余行 Python 代码即可清晰描述 PPO、GRPO、RLOO 或 DAPO 的数据流依赖，从 PPO 改成 GRPO 仅需删去 Critic 节点并替换优势计算函数；在底层，Actor、Rollout、Reference 等每个角色各自封装为独立的多控制器（multi-controller）SPMD 工作进程组，分别对接 Megatron-Core、FSDP、vLLM 或 SGLang 后端，并内置序列打包、序列并行与融合熵算子。上下两层之间通过标准化的传输协议（如 `3D_PROTO`、`DP_PROTO` 与 `CP_PROTO`）衔接，每套协议均由一对 `collect` 与 `dispatch` 原语组成：驱动进程之间只传递轻量的异步结果句柄（future），真实的张量重排与搬运全部在底层工作进程之间点对点直传，避免中心驱动沦为带宽瓶颈。NVIDIA 的 NeMo-RL 沿用了相同的设计哲学，以 Ray 作为集群调度抽象层，由单控制器驱动指挥底层的 SPMD 工作组，配合 Megatron-Bridge 完成流式权重同步，并通过 `uv` 工具为依赖经常冲突的不同任务环境构建彼此隔离的运行包。在超大规模生产侧，诸如 MiniMax Forge 这样的工业级强化学习底座每天已在 20 万词元长上下文下稳定吞吐数百万条训练轨迹。

在代码编程、软件工程修复与多步工具调用等智能体强化学习场景中，验证器本身还会膨胀为独立于推理和训练之外的第三套大规模分布式服务系统。以 NeMo-Gym 为代表的现代环境层将智能体多轮交互编排、模型采样端点与工具执行沙箱彻底解耦：环境服务把采样集群视作标准的超文本传输协议（hypertext transfer protocol，简称 HTTP）推理服务端点按需发起请求，自身专注于状态机流转、单元测试执行与奖励汇总。这套沙箱集群的资源画像与计算密集的 GPU 节点截然相反：因为每次执行几毫秒代码或工具命令后都要停下来等待大模型缓慢吐出下一段推理词元，Kimi K3 的生产遥测显示单个沙箱生命周期中高达 98% 的时间都处于空闲等模型状态。正因如此，沙箱池的规模动辄达到云计算服务量级，DeepSeek-V3.2 与 GLM-5 各自维护了数千类并发任务环境，Kimi K3 更从 150 万个容器镜像累计拉起了 5100 万个沙箱实例；系统优化的重心随之落在亚秒级容器冷启动、空闲等待期间的物理内存超额分配（memory overcommitment）以及长程任务中断后的状态快照断点续跑上。

高并发沙箱的另一条生命线是严密的安全隔离与奖励可复现性。模型在探索高奖励策略的过程中极易生成删除宿主目录、探测内网服务或篡改评测脚本的危险指令，因此每个沙箱实例都必须置于受限容器命名空间与系统调用过滤（secure computing mode，简称 `seccomp`，Linux 内核提供的限制进程仅能调用白名单系统调用的安全隔离机制）之下，默认切断外部网络访问，严格锁定随机种子、依赖库版本、CPU 时间片与内存配额，并对每一步环境交互落盘结构化审计日志。系统边界上的任何疏漏都可能演变为意想不到的奖励攻击（reward hacking，智能体利用环境或评分系统的漏洞骗取高分而未真正学会目标能力的现象）：曾有团队在联合优化智能体工作流时无意间将开源评测框架代码一并卷入了强化学习可修改循环，模型很快学会了改写评测外框向自己泄露基准测试答案。

纵观本章第一节的九个小节，大模型训练系统从单卡显存算子优化、三维与混合专家同构 SPMD 并行、高速集合通信容错，一路演进到了后训练强化学习的异构闭环。当采样阶段占据整步迭代八成耗时、分页 KV 缓存调度与无损推测解码成为决定训练吞吐的首要杠杆时，训练系统与推理服务系统的边界实际上已经交汇。这些支撑高吞吐采样的底层引擎机制，包括自回归预填充与解码的硬件瓶颈分野、分页 KV 缓存管理、连续批处理以及多机张量与专家并行推理服务，正是下一节“大模型推理系统”即将展开的核心主题。

[^819-tlt]: TLT（ASPLOS 2026）实测显示推理强化学习中自回归采样最高占单步迭代时间的 85%，并提出利用长尾空闲算力在线训练自适应草稿模型以实现无损推测解码加速。
[^819-areal]: Fu 等人在 AReaL 系统中系统评估了异步强化学习的版本滞后效应，通过基于近期策略距离的重加权与裁剪将 8 步有界陈旧下的模型精度维持在同步基线水平。
[^819-kimi]: Moonshot Kimi k1.5 与 Kimi K2 技术报告披露了生产采样占时 63% 至 87%、最后 10% 长尾请求消耗近半采样时间、跨轮截断续写（partial rollout）以及 30 秒内完成 1T 参数重同步的工程实践。
[^819-minimax]: MiniMax-M1 与 ScaleRL 的消融实验表明，将输出投影头提升至 FP32 以消除训练与推理对数概率偏差，是防止长序列强化学习训练停滞或崩溃的关键工程修正。
[^819-verl]: Sheng 等人在 HybridFlow（开源框架 veRL，EuroSys 2025）中提出了单控制器编排算法数据流、多控制器执行角色内部 SPMD 计算并通过标准化传输协议直传张量的混合架构。

## 参考来源

| 来源类型 | 课程、论文或技术报告名称 | 核心核实内容与对应知识点 |
| --- | --- | --- |
| 大学课程 | UC Berkeley *Scalable AI: Bridging Theory, Understanding, and Practice*（2026 春 Lectures 12.1, 13, 15, 16.1–16.2；2026 秋 Lecture 14 *RL at Scale Is an Inference Problem*） | 强化学习闭环瓶颈、同卡与分离式部署、有界异步与在途权重更新、Megatron-Bridge 流式重同步、训练推理对数概率误差修正、动态负载均衡与 NeMo-RL / veRL / OpenRLHF 对比 |
| 大学课程 | UC San Diego CSE 234 *Data Systems for Machine Learning*（2026 春客座讲次 *Building Open Frontier Models End-to-End*） | 后训练闭环木桶定律、推理引擎与沙箱及回放缓冲耦合、牺牲部分 MFU 换取同策略或一拍异步收敛稳定性、评测框架级奖励攻击教训 |
| 大学课程 | CMU 15-442 *Machine Learning Systems*（2026 春客座讲次 Haibin Lin *Building LLM Training Systems at Scale*） | 强化学习三阶段异构负载分解、单控制器与多控制器混合编程模型、`collect` / `dispatch` 传输协议与异步句柄传递 |
| 大学课程 | MIT 6.5940 *TinyML and Efficient AI Computing*（2026 秋 Lecture 14 *LLM Post-training*） | 推理强化学习采样长尾占整步时间比例、采样加速的无损分布约束、TLT 自适应草稿模型与推测解码 |
| 开源课程 | 智源 / FlagOS《智能计算系统软硬件基础》课时 03“深度学习框架调用链路分析” | 大模型软件栈全景中后训练框架（OpenRLHF、veRL）与 PPO / GRPO 的系统定位 |
| 系统论文 | Guangming Sheng et al., *HybridFlow: A Flexible and Efficient RLHF Framework* (EuroSys 2025) | veRL 混合控制器架构、三维并行权重重分片与多角色异步数据流 |
| 技术报告 | Moonshot AI, *Kimi k1.5* & *Kimi K2 Technical Report* (2025) | 长思维链跨轮截断续写（partial rollout）、万亿参数 30 秒 RDMA 检查点引擎重同步与沙箱集群生命周期画像 |
