# 智能体

## 从单轮无状态生成到长时程闭环智能体
<!-- 大纲 智能体基础与工具调用 -->

![](fig/react_closed_loop.svg){width=64%}

- 策略模型在闭环回路中交替执行环境观察、内部推理规划与结构化工具调用，解决单次前向解码无法一步完成的排障与变更任务。
- 大规模工具目录采用按需动态检索召回前 $K$ 个高相关 JSON Schema，在守护顶部静态前缀键值缓存的同时降低参数注意力干扰。

## 结构化参数契约校验与报错自愈机制

::: {.并排 left=55%}
```python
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
```

- 推理引擎联动上下文无关文法与有限状态机掩码约束解码，保证函数名与 JSON 语法百分百零崩溃反序列化。
- 宿主层静态类型与业务值域校验将违约入参封装为 `ERR_TYPE_MISMATCH` 等结构化观察回填上下文，驱动模型在下一轮自动修正参数。
:::

## 工具风险分级、幂等键与隔离沙箱治理

| 工具风险分级 | 典型接口示例 | 网关放行与幂等约束 | 沙箱隔离与熔断配置 |
|---|---|---|---|
| 只读探测类（`mutating=False`） | `read_file`、`query_metrics` | 鉴权通过即自动放行，天然幂等可安全重试 | 只读挂载卷、禁外网写连接、超时硬截断 |
| 受控沙箱局部写类 | 容器内改临时分支跑 `pytest` | 限定会话隔离工作区内放行，支持快照回滚 | 微虚拟机或 `seccomp` 容器、配额熔断 |
| 生产外部写类（`mutating=True`） | `scale_replicas`、`issue_refund` | 校验业务阈值或人工审批，强制唯一 `idempotency_key` | 独立审计日志、短期最小权限令牌 |

安全底线由操作系统隔离沙箱、读写分级策略网关与服务端幂等键去重共同强制执行，彻底杜绝超时重传引发重复扣款或越权破坏。

## 多轮长前缀粘性路由与键值缓存卸载

![](fig/kv_sticky_offload.svg){width=64%}

- 单次任务展开为数十轮长前缀追加请求，累计输入词元随轮数呈二次方增长，40 轮会话累计输入输出词元比高达 $163.3 : 1$。
- 在 5 至 30 s 外部沙箱等待期内经 PCIe 5.0 异步将 7.50 GiB 键值页换出至主机 DRAM（耗时约 150 ms），零空占释放 GPU HBM 服务其他并发批次。

## 粘性路由与轮询路由的前缀命中率核算

::: {.并排 left=55%}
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

- 在 40 轮 8 实例集群算例中，缓存感知粘性路由每轮仅需增量预填充 680 个新观察词元，前缀命中率高达 $96.11\%$（新预填充 30520 词元）。
- 无状态轮询分发每次丢失中间 8 轮共 6400 词元增量历史，命中率跌至 $67.43\%$，新预填充增至 255360 词元，额外消耗 8.37 倍预填充算力。
:::

## 确定性有向图工作流与自主动态智能体边界
<!-- 大纲 工作流与多智能体架构 -->

![](fig/workflow_vs_agent.svg){width=64%}

- 架构选型遵循最小必要自主权准则，凡控制流在设计期可穷举的任务优先采用代码驱动的提示链、分类路由与并行扇出扇入工作流。
- 仅当探索步数与分支走向取决于运行时未知报错或动态检索线索时，才将循环控制权移交给策略模型。

## 长程多步误差级联与确定性验证器修复

![](fig/error_cascade_verifier.svg){width=64%}

- 单步成功率 $p = 0.95$ 在无校验开环串联下按 $p^T$ 指数衰减，30 步端到端成功率跌至 $21.46\%$，50 步仅剩 $7.69\%$。
- 在每步出口嵌入语法树、静态类型与增量单测等廉价确定性验证器做局部回滚重试，可在 30 步维持 $99.63\%$（完备检出）与 $85.20\%$（$90\%$ 检出率）的高可靠度。

## 单步局部验证可靠度模型的精确核算

::: {.并排 left=55%}
```python
    caught_fail_q = (1.0 - single_step_p) * verifier_recall
    if caught_fail_q >= 1.0:
        step_eff = 0.0
    else:
        step_eff = single_step_p * (1.0 - pow(caught_fail_q, max_attempts)) / (1.0 - caught_fail_q)
    return pow(step_eff, num_steps)
```

- 设单步出错且被验证器捕获的概率为 $q = (1 - p)\, r_v$，最多允许 $m$ 次局部尝试将单步有效成功率提升至 $p_{\text{eff}} = p(1 - q^m)/(1 - q)$。
- 完备检出时单步失效率由 $(1 - p)$ 压低至 $(1 - p)^m$，残留失败风险收敛于每步 $(1 - p)(1 - r_v)$ 的验证覆盖盲区。
:::

## 子智能体独立窗口隔离与上下文垃圾回收

![](fig/subagent_context_gc.svg){width=64%}

- 父智能体常驻约 4000 词元的洁净统筹窗口，将高噪声代码搜索与日志排查委派给独立临时窗口的子智能体，完结后销毁子窗口仅回传 300 词元结构化摘要。
- 多智能体并发修改共享代码库或数据库时，强制执行独立分支工作区、固定字典序互斥锁或乐观并发控制门禁，防止丢失更新与死锁。

## 子智能体上下文隔离的词元账单对比

::: {.并排 left=55%}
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

- 在 4 子任务各运行 10 轮（每轮净增 800 词元）的基准下，单一主窗口内联执行的累计输入高达 784000 词元。
- 委派独立子智能体消化中间搜索噪声后，父子全链路累计输入降至 215000 词元，省去 $72.58\%$ 词元成本并消除跨子任务注意力污染。
:::

## 跨度树轨迹追踪、桩回放与三重循环熔断
<!-- 大纲 智能体开发与评测 -->

![](fig/trace_replay_breaker.svg){width=64%}

- 运行时按开放遥测跨度树逐轮记录提示序列 SHA-256 前缀指纹、思考原文、规范化入参状态码、细粒度延迟分解与实时会话账单。
- `MockToolHarness` 按键名排序的规范化动作签名冻结外部动态接口响应以支撑持续集成确定性回放，配合预算上限、重复指纹与数据定界三道熔断防线。

## 有状态沙箱环境终态核验与可靠性指标分叉

![](fig/stateful_eval_passk.svg){width=64%}

- SWE-bench、WebArena 与 OSWorld 在可重置容器或虚拟机快照上直接核验终态环境 $s_T$（隐藏单测通过且数据库零误伤），兼容多样化合法中间路径。
- 单次成功率 $p = 0.80$ 下，5 次尝试至少对 1 次的离线探索指标 $\text{pass@}5$ 达 $99.97\%$，而连续 5 次全合规成功的生产稳健度 $\text{pass\textasciicircum}5$ 仅 $32.77\%$。

## 动作指纹熔断与多试验稳健度无偏估计实现

::: {.并排 left=55%}
```python
    for c in success_counts:
        if c < 0 or c > trials_per_task:
            raise ValueError("成功次数越界")
        fail_ways = math.comb(trials_per_task - c, k) if (trials_per_task - c) >= k else 0
        all_ok_ways = math.comb(c, k) if c >= k else 0
        pass_at_k_sum += 1.0 - (fail_ways / denom)
        pass_hat_k_sum += all_ok_ways / denom
```

```python
            fp = canonical_action_key(step.tool_name, step.tool_args)
            action_counts[fp] = action_counts.get(fp, 0) + 1
            if action_counts[fp] > self.max_repeat_actions:
                return "ABORT_ACTION_LOOP", trajectory
```
:::

超几何无偏估计器同步核算探索上限与线上连续一致性，配合重复动作指纹熔断与单解决任务成本构成生产上线准入门禁。
