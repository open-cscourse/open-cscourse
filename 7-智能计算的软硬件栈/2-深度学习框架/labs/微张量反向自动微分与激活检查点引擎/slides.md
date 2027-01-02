# 微张量反向自动微分与激活检查点引擎实验

## 实验目标与纯 Python 引擎蓝图

<!-- 大纲 反向自动微分与动态计算图机制 -->

本实验零第三方依赖，仅用 Python 3 标准库实现完整的微张量反向自动微分（Autograd）与激活检查点引擎（`code/micrograd_ckpt.py` 与 `code/test.py`）。

- 算子与构图：实现广播规约、矩阵乘法、`layer_norm`、`relu` 与融合 `softmax_cross_entropy`
- 拓扑反传：后序 DFS 构建拓扑序，确保共享节点梯度累加且仅执行一次 `_backward`
- 显存剖析：`ActivationMemoryTracker` 按引用计数精确统计活跃激活元素数与各阶段 FLOPs
- 检查点权衡：在 16 层残差 MLP（批大小 8、维度 16、隐层 32）对比标准反传、分段检查点与全层重算

## 动态计算图前向记录与拓扑逆序 VJP

![](fig/dag_vjp.svg){width=56%}

前向构图显式分离拓扑依赖 `_parents` 与反向缓存 `_saved`；反向按后序拓扑逆序触发各节点 VJP，多路径梯度经 `_accumulate_grad` 累加，完成后立刻释放 `_saved` 激活缓冲。

## 矩阵乘法与广播偏置的 VJP 数据流

![](fig/matmul_bcast_vjp.svg){width=56%}

线性层前向矩阵乘法消耗 $2BDH$ FLOPs，反向计算输入梯度 $\bar{X}$ 与权重梯度 $\bar{W}$ 共消耗 $4BDH$ FLOPs（恰好 2 倍）；广播偏置加法无须保存前向数值，反向仅沿批维度求和规约偏置梯度 $\bar{b}$。

## 代码精读一：广播规约与拓扑反传调度

::: {.并排 left=54%}
```python
def reduce_broadcast_grad(
    grad: List[float], grad_shape: Tuple[int, ...], target_shape: Tuple[int, ...]
) -> List[float]:
    """将上游梯度沿广播维度规约回目标张量形状。"""
    if grad_shape == target_shape:
        return grad[:]
    target_numel = _prod(target_shape)
    if not target_shape:
        return [sum(grad)]
    out = [0.0] * target_numel
    t_strides = _broadcast_index_strides(target_shape, grad_shape)
    g_strides = _compute_strides(grad_shape)
    nd = len(grad_shape)
    for idx, val in enumerate(grad):
        rem = idx
        t_idx = 0
        for axis in range(nd):
            coord = rem // g_strides[axis]
            rem %= g_strides[axis]
            t_idx += coord * t_strides[axis]
        out[t_idx] += val
    return out
```

```python
def build_topo(self) -> List["Tensor"]:
    """后序深度优先遍历构建拓扑序列，每个共享节点仅访问一次。"""
    topo: List[Tensor] = []
    visited: set[int] = set()

    def dfs(node: Tensor) -> None:
        nid = id(node)
        if nid in visited:
            return
        visited.add(nid)
        for parent in node._parents:
            dfs(parent)
        topo.append(node)

    dfs(self)
    return topo
```
:::

左图用步长归零将任意高维广播梯度规约回原形状；右图通过 `visited` 集合防重访，保证残差与菱形 DAG 梯度严格累加。

## 标准反向传播的 O(L) 激活显存墙

<!-- 大纲 激活显存墙与检查点调度算法 -->

![](fig/standard_mem_wall.svg){width=56%}

每个 `ResidualMLPBlock` 须保存 776 个激活元素（层归一化 136、第一线性层 128、ReLU 256、第二线性层 256），叠加分类头 192 元素，16 层标准反传峰值攀升至 12608 元素，随深度呈 $776L + 192$ 线性增长。

## 分段激活检查点的锯齿状生命周期

![](fig/sqrt_ckpt_lifecycle.svg){width=56%}

将 16 层切为 4 段（每段 4 层）：前向在 `no_grad` 下仅保存 4 个边界检查点（512 元素），反向逐段重算 4 层（3104 元素）并即时释放，峰值严格锁定在 3616 元素（下降 71.3%）。

## 代码精读二：引用计数显存追踪器

::: {.并排 left=50%}
```python
def retain(self, tensor: "Tensor", label: str = "") -> None:
    """为计算图保存的激活张量或检查点边界增加引用计数。"""
    if tensor.is_param:
        return
    tid = id(tensor)
    count = self._refcounts.get(tid, 0)
    if count == 0:
        self._numels[tid] = tensor.numel
        self.live_elements += tensor.numel
        if self.live_elements > self.peak_elements:
            self.peak_elements = self.live_elements
        if label:
            self.timeline.append((self.phase, label, self.live_elements))
    self._refcounts[tid] = count + 1
```

```python
def release(self, tensor: "Tensor", label: str = "") -> None:
    """释放不再需要的激活张量或检查点引用，引用归零时回收统计额度。"""
    if tensor.is_param:
        return
    tid = id(tensor)
    count = self._refcounts.get(tid, 0)
    if count <= 0:
        return
    if count == 1:
        del self._refcounts[tid]
        numel = self._numels.pop(tid)
        self.live_elements -= numel
        if label:
            self.timeline.append((self.phase, label, self.live_elements))
    else:
        self._refcounts[tid] = count - 1
```
:::

追踪器自动跳过 `is_param` 静态权重，共享激活按 `id(tensor)` 引用计数去重，并在反向结束后断言 `live_elements` 归零无泄漏。

## 代码精读三：分段检查点前向丢弃与逆序重算

::: {.并排 left=56%}
```python
        for seg_idx in range(len(segments) - 1, -1, -1):
            start, end = segments[seg_idx]
            ckpt = checkpoints[seg_idx]
            need_input_grad = (seg_idx > 0) or x.requires_grad
            seg_in = ckpt.detach(requires_grad=need_input_grad)
            tracker.set_phase("recompute")
            seg_h = seg_in
            for idx in range(start, end):
                seg_h = model.blocks[idx](seg_h)
            seg_h.backward(grad=upstream_grad, release_graph=True)
            tracker.release(ckpt, label=f"free_ckpt_{start}")
            if need_input_grad:
                assert seg_in.grad is not None
                upstream_grad = seg_in.grad
                if seg_idx == 0 and x.requires_grad:
                    x._accumulate_grad(upstream_grad)
```

调度要点与极端对照：

- 前向 `with no_grad():` 仅保留每段起点 `ckpt`
- 逆序重算段内前向，重建局部图并注入 `upstream_grad`
- 反传完毕立刻 `release` 段内激活与边界检查点
- 全层重算 `run_full_recompute_step` 仅存根输入 $h_0$，峰值恒为 904 元素，但重算呈 $O(L^2)$ 增长
:::

段内仅重算一次前向，总计算倍率稳定在约 1.33 倍，而峰值显存降至 $904\sqrt{L}$。

## 帕累托权衡与多深度扩展实测

<!-- 大纲 实测基准、验证体系与评分细则 -->

![](fig/pareto_tradeoff.svg){width=56%}

实测验证三种渐近规律：标准反传 $776L + 192$（16 层 12608 / 1.000 倍），分段检查点 $904\sqrt{L}$（3616 / 降 71.3% / 1.334 倍），全层重算恒定 904（降 92.8% / 3.841 倍）。

## 自动化验证指标与实验评分细则

| 评分维度 | 分值 | 验收指标与 `python3 test.py` 实测基线 |
| --- | --- | --- |
| 基础算子与广播规约 | 20 分 | `test_1` / `test_2` 有限差分误差 6.81e-11 与 2.68e-10（阈值 1e-6） |
| 拓扑排序与防重访 | 15 分 | `test_3` 10 节点菱形图每节点仅反传 1 次，梯度误差 7.57e-09 |
| 引用计数显存追踪 | 15 分 | 精确统计前向、重算与反向 FLOPs，反传后活跃激活归零无泄漏 |
| 分段与全层检查点 | 30 分 | `test_4` / `test_5` 98 个参数梯度差 0.00e+00，16 层显存降幅 71.3% |
| 边界与训练一致性 | 20 分 | `test_6` / `test_7` 支持非整除分段，5 步 SGD 轨迹差 0.00e+00 |

验收命令：在 `code/` 目录执行 `python3 micrograd_ckpt.py` 与 `python3 test.py`，全部 7 项测试输出 `PASS` 且退出码为 0。
