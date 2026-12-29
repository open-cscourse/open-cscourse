# 强化学习训练系统

## 三阶段异构闭环与角色显存账本
<!-- 大纲 异构闭环与部署架构 -->

![单步异构闭环与 72B 静态显存对比](fig/rl_loop_roles.svg){width=52%}

后训练单步闭环串联了访存受限采样、验证打分与算力受限训练，采样常占整步耗时的 63% 至 87%。GRPO 用同提示词组内采样均值替代 Critic，将 72B 静态显存从 2734.0 GiB 降至 1661.1 GiB。

## 同卡时分复用与分离式异步流水对比

![同卡时分切换与分离式一拍流水时间线](fig/colocated_vs_disagg.svg){width=52%}

同卡时分复用让推理与训练轮流占用同一批 GPU，契合严格同策略更新，但每步需承受睡眠切换与长尾空等。分离式部署靠 RDMA 跨池广播权重，支持一拍有界陈旧流水以隐藏采样时间。

## 部署模式吞吐模拟与有界陈旧权衡

:::: {.并排 left=55%}
::: {.列}
```python
    coloc_step_s = max_roll + switch_s + full_cluster_train_s
    coloc_total_s = steps * coloc_step_s
    coloc_busy = (mean_roll + full_cluster_train_s) / coloc_step_s

    # 分离式异步流水：采样池跨步连续拉取提示词消除同步屏障，与训练池并行重叠
    roll_stage_s = mean_roll / rollout_gpu_ratio
    train_stage_s = full_cluster_train_s / (1.0 - rollout_gpu_ratio)
    pipe_stage_s = max(roll_stage_s, train_stage_s) + rdma_sync_s
```
:::
::: {.列}
相同总卡数按 7:3 划分采样池与训练池后，8 步总耗时从同卡同步的 920.0 s 降至 466.0 s，有效忙碌率从 43.5% 升至 85.8%。

AReaL 按近期策略距离重加权将 8 步滞后精度稳在同步基线 42.0，工业界生产则普遍选用同步或一拍异步换取收敛稳定。
:::
::::

## 长思维链木桶效应与异构动态均衡
<!-- 大纲 长尾采样与无损加速 -->

![长思维链木桶空转与动态跨轮续写对比](fig/long_tail_mitigation.svg){width=54%}

长思维链批次中最后 10% 超长请求消耗近半采样时间，同步屏障迫使八成推理卡原地空转。系统通过在线迁移请求与分页 KV 缓存，并配高吞吐 TP2 与低延迟 TP8 异构实例分流长短序列。

## 跨轮截断续写与无损推测解码

:::: {.并排 left=54%}
::: {.列}
```python
                run = min(rem_budget, rem_tok)
                rem_budget -= run
                rem_tok -= run
                part_useful += run
                if rem_tok == 0:
                    part_done.append((orig_len, ver_cnt + 1))
                else:
                    next_carry.append((rem_tok, orig_len, ver_cnt + 1))
        carry.extend(next_carry)
```
:::
::: {.列}
跨轮截断续写设定单步词元预算，未完结长样本留存前缀下轮续写，采样槽位利用率从 26.9% 升至 100% 且完整保留 11.5% 超长回答。

采样加速须保证输出分布严格无损，TLT 利用长尾空闲算力在线微调草稿模型做推测解码，在 veRL 上实现 1.7 至 2.1 倍提速。
:::
::::

## 零落地流式分桶权重重同步
<!-- 大纲 数值对齐与混合编排 -->

![训练分片向推理张量并行的流式权重重同步](fig/weight_resharding.svg){width=56%}

训练器多维分片权重每步均须转换为推理侧张量加专家并行布局，全量汇聚或落盘会引发显存溢出。Megatron-Bridge 与 Kimi 检查点引擎采用 256 MiB 流式分桶经 RDMA 直发子块，30 秒推完 1T 参数。

## 训练与推理内核数值偏差指数放大

![训练与推理对数概率微差累积发散及截断](fig/logprob_mismatch.svg){width=56%}

推理分页注意力加低精度解码与训练序列打包 BF16 核函数存在浮点归约次序微差，MoE 临界门控还会引发专家路由抖动。单词元 $10^{-3}$ 微差沿长链在 $\exp(\sum \delta_t)$ 上指数放大，须将对数概率误差监控在 1.05 内。

## 内核对齐与重要性采样截断修正

:::: {.并排 left=54%}
::: {.列}
```python
    seq_log_sum = sum(token_logprob_diffs)
    raw_seq_ratio = math.exp(min(seq_log_sum, 80.0))

    token_ratios = [math.exp(d) for d in token_logprob_diffs]
    tis_ratios = [min(r, tis_cap) for r in token_ratios]
    lo, hi = 1.0 - icepop_tol, 1.0 + icepop_tol
    icepop_ratios = [r if lo <= r <= hi else 0.0 for r in token_ratios]
```
:::
::: {.列}
算子侧将 `lm_head` 升至 FP32、重放采样 MoE 路由掩码并引入批次无关核函数，从源头压低两端概率分歧。

损失侧对 2048 词元长链施加 TIS 上限截断与 IcePop 区间外梯度清零，阻断 $2.35 \times 10^9$ 的序列比值爆炸并将有效比值稳在 1.01。
:::
::::

## 混合控制器架构与跨并行传输协议

![混合控制器与高并发验证沙箱池架构](fig/hybrid_controller_sandbox.svg){width=54%}

veRL 与 NeMo-RL 以顶层单控制器驱动用十余行代码编排多角色算法 DAG，底层多控制器工作组各自执行高吞吐 SPMD 计算，并借成对的 `collect` 与 `dispatch` 传输协议在工作进程间点对点直传张量。

## 高并发验证沙箱池隔离与推理交汇

![高并发沙箱服务池与强化学习闭环耦合](fig/hybrid_controller_sandbox.svg){width=52%}

智能体沙箱高达 98% 时间都在等待模型输出，千万级容器池重点优化亚秒级启动、空闲内存超额分配与断点续跑，并靠 `seccomp`、禁网与配额防奖励攻击；底层采样瓶颈至此自然衔接下一节大模型推理系统。
