# 代码生成与AI应用

## 本节逻辑脉络与第 8 章全栈汇聚

<!-- 大纲 代码生成 -->

![](fig/roadmap.svg){width=62%}

本节将第 8 章训练、推理、检索、评测与智能体技术栈汇聚至代码生成、企业级大模型应用平台以及迈向物理世界的具身智能与世界模型。

## 从实时 FIM 补全到仓库级软件工程智能体

![](fig/codegen_pipeline.svg){width=61%}

上层以 `<PRE> 前缀 <SUF> 后缀 <MID>` 重排配合前缀缓存与投机解码实现百毫秒补全；下层借 AST 签名骨架、差异补丁与容器沙箱执行自修复。

## FIM 序列重排、唯一锚点补丁与跨文件 AST 骨架

::: {.并排 left=48%}
```python
def build_fim_prompt(source: str, cursor_offset: int, suffix_limit: int = 1024) -> str:
    """按前缀-后缀-中间（PSM）格式重排光标处上下文，供自回归模型感知首尾约束。"""
    prefix = source[:cursor_offset]
    suffix = source[cursor_offset : cursor_offset + suffix_limit]
    return f"<PRE>{prefix}<SUF>{suffix}<MID>"
```

```python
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
:::

PSM 重排令自回归解码同时感知光标首尾；跨文件 AST 骨架折叠无关函数体，在严格词元预算内完整保留被调用接口类型签名。

## 生产级企业大模型应用平台全栈架构

<!-- 大纲 大模型应用架构案例 -->

![](fig/enterprise_ai_arch.svg){width=58%}

统一网关执行词元令牌桶限流与故障熔断；输入护栏同预填充异步并行隐藏延迟；三级缓存与大小模型级联协同隐式留存率埋点驱动数据飞轮。

## 租户词元令牌桶限流与并行护栏级联分流实现

::: {.并排 left=48%}
```python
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

```python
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
```
:::

词元令牌桶按输入加预估最大输出扣减配额；并行护栏耗时取最大值隐藏延迟，低置信小模型请求自动升级回退旗舰大模型兜底质量。

## 三级级联路由帕累托核算与线上数据飞轮指标

| 路由架构方案 | 旗舰模型承载比 | 平均响应延迟 | 每千次请求成本 | 综合任务准确率 |
|---|---|---|---|---|
| 全量调用旗舰大模型 | `100%` | `820.0 ms` | `$8.50` | `98.0%` |
| 全量调用轻量小模型 | `0%` | `135.0 ms` | `$0.40` | `70.0%` |
| 语义缓存加级联路由 | `30%`（含 `5%` 回退） | `319.8 ms` | `$2.76` | `98.0%` |

三级级联无损维持 `98.0%` 准确率并削减 `67.5%` 算力成本；线上联合追踪即时接受率与远期留存率筛出高质量轨迹回流 8.3.3 后训练。

## 具身智能快慢双系统与潜空间世界模型闭环

<!-- 大纲 具身智能与世界模型 -->

![](fig/embodied_world_model.svg){width=61%}

低频 VLA 慢系统负责开放语义任务拆解，机载边缘 SoC 高频实时快系统守住物理制动包线，潜空间世界模型支撑零碰撞反事实前瞻推演。

## 硬实时制动安全包线核算与潜空间反事实规划

::: {.并排 left=48%}
```python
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

```python
            for act in seq:
                z, risk = self.predict_next_latent(z, act)
                max_risk = max(max_risk, risk)
                effort += 0.02 * (act[0] * act[0] + act[1] * act[1])
            if max_risk > risk_limit:
                continue
            goal_dist = math.hypot(z[0] - self.goal[0], z[1] - self.goal[1])
            total_cost = goal_dist + effort
```
:::

机载 `200 Hz` 回路将 $1.5\ \text{m/s}$ 下总停车距离压至 `0.195 m`；潜空间世界模型提前剪枝碰撞分支，免除真实硬件物理碰撞试错。

## 第 8 章三类代表性 AI 系统架构统一性总结

| 系统形态 | 高信噪比数据与上下文入口 | 分层训练与低延迟推理引擎 | 环境验证反馈与进化闭环 |
|---|---|---|---|
| 代码生成系统 | FIM 首尾重排、跨文件 AST 签名骨架加混合检索 | 增量前缀键值缓存加高接受率投机解码 | 4.1.13 隔离容器沙箱编译单测与迭代自修复 |
| 企业大模型平台 | 静态前缀置顶、父子块混合精排与 PII 脱敏 | 词元令牌桶限流、语义缓存加大小模型级联 | 并行护栏、高危人工审批与远期留存率数据飞轮 |
| 具身与世界模型 | 遥操作示教、跨本体共享与物理仿真域随机化 | 低频多模态 VLA 规划加机载边缘百赫兹伺服 | 紧凑潜空间世界模型反事实推演与接触力矩反馈 |

数字软件与物理具身系统共享“提纯上下文入口、快慢大小分层推理、可靠环境验证闭环”主线，至此圆满收束第 8 章训练与推理系统。
