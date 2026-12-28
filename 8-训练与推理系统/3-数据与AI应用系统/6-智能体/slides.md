# 智能体

## 本节逻辑脉络与核心问题

<!-- 大纲 智能体基础与工具调用 -->

![](fig/roadmap.svg){width=63%}

围绕长时序闭环中的策略模型、外部沙箱与推理集群协同，本节依次剖析安全工具调用与缓存机制、工作流与多智能体架构及有状态环境评测。

## 结构化工具调用闭环与推理缓存卸载时间线

![](fig/react_kv_timeline.svg){width=60%}

按需工具检索加文法约束解码与分级幂等沙箱构筑安全调用链路；粘性路由与工具等待期键值缓存主机内存卸载守住高输入输出比吞吐。

## 工具参数契约校验与多轮粘性路由词元核算

::: {.并排 left=52%}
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
:::

类型失配转为结构化报错码回填上下文以驱动模型自愈；粘性路由在 40 轮会话中将前缀键值缓存命中率维系在 `96.1%`。

## 确定性编排工作流、自主智能体与子智能体隔离

<!-- 大纲 工作流与多智能体架构 -->

![](fig/workflow_vs_multiagent.svg){width=62%}

控制流可穷举任务优先采用代码驱动工作流；复杂探索任务借独立窗口的子智能体消化数万词元中间噪声，仅回传精炼结论实现垃圾回收。

## 长程误差级联指数衰减与单步确定性验证修复

![](fig/error_cascade_verifier.svg){width=62%}

单步 `95%` 成功率经 `30` 步无校验即跌至 `21.5%`；在每步出口嵌入语法、类型或单测确定性验证器做局部拦截重试可恢复至 `99.6%`。

## 单步验证可靠度与子智能体上下文隔离核算

::: {.并排 left=50%}
```python
    caught_fail_q = (1.0 - single_step_p) * verifier_recall
    if caught_fail_q >= 1.0:
        step_eff = 0.0
    else:
        step_eff = single_step_p * (1.0 - pow(caught_fail_q, max_attempts)) / (1.0 - caught_fail_q)
    return pow(step_eff, num_steps)
```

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
:::

局部验证将单步失效率压至高阶幂次小量；独立子智能体窗口在 `4` 子任务算例中省去 `72.6%` 的累计输入词元开销。

## 全链路轨迹追踪、桩回放与有状态环境终态评测

<!-- 大纲 智能体开发与评测 -->

![](fig/agent_eval_harness.svg){width=61%}

轨迹追踪与确定性工具桩回放攻克偶发死循环复现难题；有状态沙箱直接核验容器与数据库终态，并以 `pass^k` 严格度量生产连续稳健度。

## 循环动作指纹熔断与生产稳健度无偏估计实现

::: {.并排 left=50%}
```python
            fp = canonical_action_key(step.tool_name, step.tool_args)
            action_counts[fp] = action_counts.get(fp, 0) + 1
            if action_counts[fp] > self.max_repeat_actions:
                return "ABORT_ACTION_LOOP", trajectory

            schema_err = validate_tool_call(self.specs, step.tool_name, step.tool_args)
            if schema_err is not None:
                res = ToolResult(False, schema_err, "ERR_SCHEMA", 1)
```

```python
    for c in success_counts:
        if c < 0 or c > trials_per_task:
            raise ValueError("成功次数越界")
        fail_ways = math.comb(trials_per_task - c, k) if (trials_per_task - c) >= k else 0
        all_ok_ways = math.comb(c, k) if c >= k else 0
        pass_at_k_sum += 1.0 - (fail_ways / denom)
        pass_hat_k_sum += all_ok_ways / denom
```
:::

规范化动作指纹计数及时截断病态重复调用死循环；超几何无偏估计同步核算离线探索上限 `pass@k` 与线上连续全对率 `pass^k`。

## 智能体系统工程三大技术支柱核心对照

| 工程层级 | 核心系统矛盾 | 关键架构与算法机制 | 配套跨层底座与安全门禁 |
|---|---|---|---|
| 工具调用与推理 | 语法越权风险与长前缀高输入输出比 | 按需检索 Schema、ReAct 自愈、幂等键 | 8.2.3 约束解码、4.1.13 沙箱、8.2.2 缓存卸载 |
| 工作流与多智能体 | 误差级联指数衰减与单窗口只进不出膨胀 | 最小自主权工作流、单步验证器、子智能体隔离 | 5.1.4 互斥锁、4.3.3 并发事务与全局词元预算 |
| 可观测开发与评测 | 外部接口非确定性漂移与线上连续可靠性 | 跨度树轨迹追踪、冻结桩回放、指纹熔断 | 容器数据库终态检验、`pass^k` 与 9.1.10 防注入 |

智能体闭环架构与有状态评测体系就绪后，第 8.3.7 节将深入代码生成系统、典型应用案例与具身世界模型。
