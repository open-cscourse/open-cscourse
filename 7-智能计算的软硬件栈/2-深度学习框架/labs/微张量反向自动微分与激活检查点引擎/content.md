# 微张量反向自动微分与激活检查点引擎实验

## 实验背景与核心目标

现代深度学习框架之所以能够训练拥有数十亿乃至数千亿参数的深度神经网络，背后依赖两项紧密耦合的系统基石：其一是基于动态计算图的反向模式自动微分（Reverse-Mode Automatic Differentiation，简称 Autograd），它以与一次前向计算同量级的运算代价，高效求取标量损失对海量模型参数的精确梯度；其二是激活检查点（Activation Checkpointing，又称梯度检查点或重计算），它通过在反向传播期间局部重算前向激活，主动以可控的额外计算开销换取显存占用的大幅缩减，从而突破深层模型训练中的显存容量上限。

在实际使用 PyTorch、MindSpore 等生产级框架时，用户往往只需调用张量运算与反向传播接口，便能在毫秒间拿到全部参数梯度，却很难直观看到计算图节点在内存中如何串联、广播操作反向时如何沿被扩展维度规约梯度、共享节点的梯度为何必须累加且不能重复反传，以及标准反向传播中随着层数线性攀升的活跃激活显存究竟是如何被分段检查点压缩至次线性量级的。

本实验不依赖任何第三方数值计算库，完全基于 Python 3 标准库，带领读者从零剖析并实现一套结构清晰、可量化度量的微张量自动微分与激活检查点引擎（核心代码位于 `code/micrograd_ckpt.py`，验证套件位于 `code/test.py`）。围绕一台可配置深度 L 的残差多层感知机（Residual MLP），本实验设定四项递进目标。第一，掌握动态计算图的后序拓扑排序与反向向量-雅可比积（Vector-Jacobian Product，简称 VJP）调度机制，确保多分支与共享节点上的梯度严格累加且每个节点仅执行一次反传。第二，推演并实现二维矩阵乘法、广播逐元素运算、层归一化（LayerNorm）、修正线性单元（ReLU）以及数值稳定的融合 Softmax 交叉熵损失的前反向算子，并通过中心有限差分（Central Finite Difference）将解析梯度误差校验至远低于 1e-6。第三，构建基于引用计数的激活显存与浮点运算量（FLOPs）追踪器 `ActivationMemoryTracker`，精确刻画每一步前向保存、重算再生与反向释放的瞬时活跃元素数量。第四，在同一 16 层残差网络上系统对比标准反向传播、每 $\sqrt{L}$ 层分段检查点以及全层重算检查点三种策略，既在数值上验证全部 98 个参数张量的梯度误差严格达到 0.00e+00（满足小于 1e-11 的数值等价准则），又在系统层面定量刻画显存与计算量之间的帕累托权衡曲线。

完成全部代码阅读、任务实现与基准测试建议安排 2 至 3 学时，所有脚本在普通单核 CPU 上即可在 1 秒内完成全套验证。

## 动态计算图与反向自动微分机制

深度神经网络的一次训练迭代本质上是在求一个复合标量函数 $\mathcal{L}(\theta) \in \mathbb{R}$ 对高维参数向量 $\theta \in \mathbb{R}^P$ 的梯度。若采用前向模式自动微分，每求一个输入分量的偏导数都需要遍历整张计算图，计算代价与参数量 $P$ 成正比，对于动辄百万乃至十亿参数的网络完全不可行。反向模式自动微分利用链式法则的对偶形式，从输出标量 $\mathcal{L}$ 逆向传播上游梯度：设某个算子 $y = f(x_1, \dots, x_m)$，已知标量损失对输出张量的上游梯度 $\bar{y} = \partial \mathcal{L} / \partial y$，则该算子只需局部计算每个输入对应的向量-雅可比积 $\bar{x}_i = \bar{y}^\top J_{f, x_i}$ 并累加至父节点梯度槽位中。由于反向遍历整张计算图仅需一次，无论参数量 $P$ 多大，求取全部参数梯度的总运算量都只约为前向计算的 2 倍。

在“定义即运行”（Define-by-Run）的动态计算图范式下，框架并不预先静态编译整张网络，而是在前向执行每个张量算子时即时构造有向无环图（Directed Acyclic Graph，简称 DAG）。本引擎的 `Tensor` 对象在底层采用一维连续浮点列表 `data` 搭配形状元组 `shape` 存储张量，并在开启梯度追踪时记录两类关键元数据：`_parents` 保存当前节点所依赖的上游输入张量，用于决定反向传播的拓扑依赖关系；`_saved` 保存该算子在反向求导时真正需要读取数值的张量缓存，类似 PyTorch 中自定义的 `save_for_backward` 机制。将拓扑依赖 `_parents` 与数值缓存 `_saved` 明确分离，是精确控制激活显存驻留的关键设计。例如，逐元素加法 `a + b` 的反向求导仅需知晓两个输入张量的形状以完成广播规约，完全不需要在内存中保留 `a` 与 `b` 的前向数值缓冲，因此其 `_saved` 为空元组；相反，矩阵乘法与 ReLU 在反向时必须读取前向激活或符号掩码，故须将对应张量登记进 `_saved`，并在该节点反传结束后第一时间释放。

当计算图中存在跳跃连接、残差分支或权重共享时，同一中间节点可能作为多条路径的共同输入，形成菱形或多路汇合的 DAG 结构。如果反向传播简单地沿父指针递归调用，共享节点会被重复访问多次，在深层残差网络中甚至引发指数级的重复求导与梯度倍增错误。正确的做法是先从标量损失出发，借助集合 `visited` 执行后序深度优先遍历（Post-Order DFS），保证每个唯一节点编号仅入列一次，从而得到合法的拓扑序列 `topo`；随后沿 `reversed(topo)` 逐节点触发闭包 `_backward`，所有汇入同一上游节点的偏导数通过 `_accumulate_grad` 执行原地加法累加，待该节点所有下游分支的梯度全部汇齐之后，才会轮到该节点自身继续向上游反传并释放 `_saved` 缓存。下图展示了多分支菱形计算图的前向记录与后序拓扑逆序 VJP 调度流程。

![动态计算图前向记录与后序拓扑逆序 VJP 调度流程，共享节点 s 经多条分支汇聚梯度后仅执行一次反传并即时释放保存缓存。](fig/dag_vjp.svg){width=94%}

在线性层 `Z = X @ W + b` 中，矩阵乘法与偏置广播相加构成了深度网络最主要的计算与访存模式。设输入激活 $X$ 形状为 $(B, D)$，权重矩阵 $W$ 形状为 $(D, H)$，偏置向量 $b$ 形状为 $(H,)$，则前向矩阵乘法 $Y = XW$ 的浮点运算量为 $2BDH$（每次乘加计为 2 次浮点运算），而偏置加法通过隐式广播把形状为 $(H,)$ 的向量沿批维度 $B$ 复制到 $(B, H)$ 上完成逐元素相加。进入反向阶段，给定上游梯度 $\bar{Z} \in \mathbb{R}^{B \times H}$，广播加法的局部雅可比矩阵对 $Y$ 为单位映射，故 $\bar{Y} = \bar{Z}$ 直接透传；对偏置 $b$ 而言，前向广播相当于把同一份参数复制并分发给了 $B$ 条样本路径，根据多变量链式法则，反向时必须沿被广播扩展的批维度执行求和规约，即 $\bar{b}_j = \sum_{i=0}^{B-1} \bar{Z}_{i, j}$。随后，矩阵乘法的反向 VJP 利用前向保存的 $X$ 与 $W$ 分别计算输入梯度 $\bar{X} = \bar{Y} W^\top$（消耗 $2BDH$ 次浮点运算）与权重梯度 $\bar{W} = X^\top \bar{Y}$（同样消耗 $2BDH$ 次浮点运算）。由此可见，仅就矩阵乘法而言，一次反向传播的浮点运算量恰好是前向计算的 2 倍，这也奠定了后续分析检查点重计算开销倍率的数学基础。下图直观呈现了矩阵乘法与广播偏置加法的前反向数据流及最小缓存边界。

![二维矩阵乘法与广播偏置加法的前反向 VJP 数据流，矩阵乘法保存输入与权重用于计算两路转置乘，偏置广播无须保存前向数值仅沿批维度规约梯度。](fig/matmul_bcast_vjp.svg){width=94%}

除线性层外，深度残差网络还包含层归一化、激活函数与分类损失三个核心组件。层归一化 `layer_norm` 沿特征维度 $D$ 对每条样本计算均值 $\mu$ 与方差 $\sigma^2$，标准化得到 $\hat{x} = (x - \mu) / \sqrt{\sigma^2 + \epsilon}$，再施加仿射缩放 $\gamma \odot \hat{x} + \beta$。为了避免把归一化拆成十余个细粒度基础算子导致中间缓冲成倍膨胀，本引擎将其实现为融合可微算子：前向仅保存标准化张量 $\hat{x}$（$B \times D$ 个元素）与标准差倒数 `inv_std`（$B$ 个元素），反向直接套用层归一化解析 VJP 公式，在单次行遍历中同步完成对 $\gamma$、$\beta$ 与输入 $x$ 的梯度回传。同样地，分类损失 `softmax_cross_entropy` 先减去每行最大值以防指数溢出，仅在 `_saved` 中保存概率分布张量 `probs`（$B \times C$ 个元素），反向梯度简洁地退化为 `(probs - one_hot) / B`，兼具数值稳定性与极低缓存占用。

## 深度网络的激活显存墙与检查点调度

在深度神经网络训练中，显存占用主要由四部分构成：模型参数、参数梯度、优化器状态以及前向传播保留的中间激活。对于固定宽度与层数的模型，前三者的大小仅与参数总量有关，与批大小和序列长度无关；唯独前向中间激活会随着批大小 $B$、隐藏维度与网络深度 $L$ 同步线性扩张。在标准反向传播策略下，第 $l$ 层的反向 VJP 必须等待其后全部 $L - l$ 层完成前向与反向后才能执行，因此所有 $L$ 层保存的中间激活都必须在整个前向阶段持续驻留内存，直到反向传播的波前扫过对应层后才能逐层释放。

以本实验构建的 `DeepResidualMLP` 为例，网络由 $L$ 个前置层归一化残差块 `ResidualMLPBlock` 顺序堆叠而成，并在顶端接一个线性分类头与融合 Softmax 交叉熵损失。每个残差块计算 $y = x + \text{ReLU}(\text{LN}(x) W_1 + b_1) W_2 + b_2$。在批大小 $B = 8$、模型维度 $D = 16$、隐藏层宽度 $H = 32$、类别数 $C = 8$ 的实验配置下，我们可以逐项精确核算单个残差块在开启自动微分时需要向 `ActivationMemoryTracker` 登记的激活元素数（模型权重属于静态参数，不计入动态激活显存）：层归一化保存 $\hat{x}$（$8 \times 16 = 128$）与 `inv_std`（8），共 136 个元素；第一层矩阵乘法保存归一化后的输入 `xn`（128 个元素）；ReLU 保存预激活 `z1`（$8 \times 32 = 256$ 个元素）；第二层矩阵乘法保存激活输出 `a1`（$8 \times 32 = 256$ 个元素）；两次广播偏置加法与残差连接加法均不保存前向数据。四项相加，单个残差块精确占用 $136 + 128 + 256 + 256 = 776$ 个激活元素。再加上顶层分类头矩阵乘法保存的 $h_L$（128 个元素）与交叉熵保存的概率矩阵 `probs`（$8 \times 8 = 64$ 个元素，合计 192 个元素），标准反向传播在深度为 $L$ 时的峰值活跃激活元素数满足精确解析式 $776L + 192$。当 $L = 16$ 时，峰值达到 $16 \times 776 + 192 = 12608$ 个元素，呈现出随深度线性筑起的 $O(L)$ 激活显存墙，如下图所示。

![标准反向传播在 16 层残差网络上的活跃激活驻留曲线，前向阶段每层累加 776 个激活元素并在损失回传起点触及 12608 峰值，随后在反向阶段逐层释放归零。](fig/standard_mem_wall.svg){width=94%}

激活检查点技术打破 $O(L)$ 显存墙的核心思想非常直接：既然深度网络的前向计算是确定性的，前向阶段就不必把所有层的细粒度中间激活全部留在显存里，只需每隔若干层挑选少量层间边界张量作为检查点（Checkpoint）留存，其余层内激活一律在 `no_grad` 模式下计算完毕后即时丢弃；进入反向传播时，按从深到浅的顺序逐段读取对应的边界检查点，在局部重新执行该段的前向计算以重建局部计算图与段内激活，随即完成该段反传并立刻释放段内全部保存张量与已过期的边界检查点。

假设将 $L$ 层网络均分为 $S = L / K$ 个长度为 $K$ 层的连续分段。每条段边界检查点仅为一个形状 $(B, D)$ 的残差流张量（在本实验配置下仅占 128 个元素，不到单层完整激活 776 个元素的六分之一）。在前向阶段，系统仅积累 $S$ 个边界检查点，总占存 $128S$ 个元素；在反向阶段处理最深的分段时，内存中同时驻留 $S$ 个边界检查点以及当前活跃分段内 $K$ 层重建出的全部激活（$776K$ 个元素），总峰值显存为 $128(L / K) + 776K$。由均值不等式可知，当分段长度取 $K = \lfloor\sqrt{L}\rfloor$（使得分段数与段内层数同阶）时，峰值激活显存从 $O(L)$ 骤降至 $O(\sqrt{L})$。具体到 $L = 16$、$K = 4$ 的情形，前向仅留存 $h_0, h_4, h_8, h_{12}$ 共 4 个检查点（512 个元素），反向逐段重算 4 层（3104 个元素）并在每段结束后立即清空段内激活与当前检查点，活跃显存轨迹呈现出高度严格受控于 3616 个元素（较标准反传下降 71.3%）的锯齿波形，如下图所示。

![每 sqrt(L) 层分段检查点在 16 层网络上的锯齿状激活生命周期，前向无梯度仅存 4 个边界共 512 元素，反向逐段重算 4 层并即时回收，峰值严格锁定在 3616 元素。](fig/sqrt_ckpt_lifecycle.svg){width=94%}

在计算代价方面，每 $\sqrt{L}$ 层分段检查点在整个反向阶段对每一层恰好额外执行了 1 次前向重算。由于标准反向传播的总浮点运算量约为前向 1 份加反向 2 份（合计约 3 份前向代价），引入 1 份额外重算后总计算量变为约 4 份前向代价，总计算倍率稳定在 $4 / 3 \approx 1.33$ 倍，几乎不随网络深度 $L$ 恶化。作为极端对照，本实验同时实现了第三种策略：全层重算检查点（`run_full_recompute_step`）。该策略仅把网络最底端的输入张量 $h_0$（128 个元素）留作唯一的 $O(1)$ 边界检查点；反向传播至第 $l$ 层时，每次都从 $h_0$ 出发在 `no_grad` 模式下无构图重算第 $0$ 至 $l - 1$ 层得到 $h_l$，再单独为第 $l$ 层开启自动微分完成前向构图与单层反传并立刻释放。这样一来，无论网络有多深，峰值活跃激活永远恒定为 1 个根检查点加 1 个活跃层，即 $128 + 776 = 904$ 个元素（严格 $O(1)$ 复杂度，在 $L = 16$ 时显存较标准反传骤降 92.8%）；代价则是重算层数累加为 $\sum_{l=0}^{L-1} (l + 1) = L(L + 1) / 2$，呈现 $O(L^2)$ 增长，在 16 层时便已需要 136 次块前向重算，总计算倍率飙升至 3.841 倍。三种策略共同勾勒出存储空间与计算时间之间清晰的理论边界。

## 实验任务与代码架构导读

实验目录 `code/` 下包含两个纯 Python 3 文件：`code/micrograd_ckpt.py` 实现完整的微张量引擎、显存与算力追踪器、残差 MLP 网络以及三种反向传播策略；`code/test.py` 提供 7 项自动化单元测试与基准验证。建议读者按以下四项循序渐进的实验任务精读并动手改造引擎核心模块。

任务一：剖析广播梯度规约与拓扑反传引擎。首先定位 `code/micrograd_ckpt.py` 中的辅助函数 `reduce_broadcast_grad`，理解它是如何借助步长归零技巧（对目标形状中长度为 1 或前导补齐的维度将索引步长置 0），把任意高维广播后的上游梯度精确求和映射回原始输入形状的。其核心实现如下：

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

接着阅读 `Tensor` 类的 `build_topo` 与 `backward` 方法，重点观察两点细节：第一，`visited` 集合以 `id(node)` 去重，保证在残差连接或菱形共享分支中同一节点绝不重复反传；第二，当 `release_graph` 为真且节点执行完自身 `_backward` 后，引擎立刻调用 `_release_saved` 释放 `node._saved` 并将其清空，这正是标准反传与分段检查点在反向阶段能够实时回收激活显存的底层开关。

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

def backward(
    self,
    grad: Optional[List[float]] = None,
    release_graph: bool = True,
) -> List["Tensor"]:
    """按拓扑逆序执行向量-雅可比积（VJP），并在节点完成后释放保存激活。"""
    if grad is None:
        if self.numel != 1:
            raise ValueError("非标量张量调用 backward() 必须显式提供上游梯度 grad")
        self.grad = [1.0]
    else:
        if len(grad) != self.numel:
            raise ValueError(f"上游梯度长度 {len(grad)} 与张量元素数 {self.numel} 不匹配")
        self._accumulate_grad(grad)

    topo = self.build_topo()
    prev_phase = _ACTIVE_TRACKER.phase if _ACTIVE_TRACKER is not None else None
    if _ACTIVE_TRACKER is not None:
        _ACTIVE_TRACKER.set_phase("backward")
    try:
        for node in reversed(topo):
            if node.grad is None:
                continue
            node._backward()
            node._backward_calls += 1
            if release_graph and node._saved:
                _release_saved(node._saved, label=f"free:{node._op}")
                node._saved = ()
    finally:
        if _ACTIVE_TRACKER is not None and prev_phase is not None:
            _ACTIVE_TRACKER.set_phase(prev_phase)
    return topo
```

任务二：验证引用计数激活显存追踪器。若同一中间激活张量同时被两个不同算子保存在 `_saved` 中（例如残差块中某一输出同时馈入两条分支），直接按算子次数叠加元素数会导致重复计数。`ActivationMemoryTracker` 借鉴了 PyTorch 存储对象引用计数机制，仅在某张量引用计数由 0 升至 1 时计入 `live_elements` 并刷新峰值 `peak_elements`，仅在引用计数由 1 降至 0 时扣除对应元素数，同时自动忽略 `is_param` 为真的模型权重。请对照 `retain` 与 `release` 源码核对其不变量，并确认每次完整反向传播结束后 `live_elements` 必须精确归零，从而杜绝计算图环引用或激活泄漏。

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

任务三：精读并跟踪分段激活检查点调度器 `run_sqrt_checkpoint_step`。注意该函数的三个精巧边界处理：第一，前向阶段包裹在 `with no_grad():` 上下文中，仅在每段起点将边界张量 `h` 压入 `checkpoints` 并调用 `tracker.retain`，段内各层的临时激活不会进入任何 `_saved` 元组；第二，顶层分类头只有 1 层，直接通过 `h.detach(requires_grad=True)` 截断上游图并反传拿到 `upstream_grad`（即 $\partial \mathcal{L} / \partial h_L$）；第三，按段逆序循环时，先将当前段检查点分离为新的可微叶节点 `seg_in`，切换追踪阶段为 `"recompute"` 重跑段内前向，再把上一轮传来的 `upstream_grad` 注入 `seg_h.backward`，完成后立刻释放当前段检查点，并把 `seg_in.grad` 接力给前一段作为新的上游梯度。

```python
def run_sqrt_checkpoint_step(
    model: DeepResidualMLP,
    x: Tensor,
    targets: Sequence[int],
    segment_size: Optional[int] = None,
) -> Tuple[float, RunMetrics]:
    """策略 2：分段激活检查点，默认每 sqrt(L) 层保存一次边界激活（O(sqrt(L)) 显存）。"""
    model.zero_grad()
    L = model.num_layers
    k = segment_size if segment_size is not None else max(1, int(math.isqrt(L)))
    segments: List[Tuple[int, int]] = [
        (start, min(start + k, L)) for start in range(0, L, k)
    ]

    tracker = ActivationMemoryTracker()
    with track_memory(tracker):
        tracker.set_phase("forward")
        checkpoints: List[Tensor] = []
        h = x.detach(requires_grad=False)
        with no_grad():
            for start, end in segments:
                checkpoints.append(h)
                tracker.retain(h, label=f"ckpt_seg_{start}")
                for idx in range(start, end):
                    h = model.blocks[idx](h)

        # 顶层分类头仅 1 层，直接开启自动微分并反传至 h_L
        h_top = h.detach(requires_grad=True)
        logits = (h_top @ model.w_head) + model.b_head
        loss = softmax_cross_entropy(logits, targets)
        loss_val = loss.data[0]
        loss.backward(release_graph=True)
        assert h_top.grad is not None
        upstream_grad = h_top.grad

        # 按段逆序：重算段内前向 -> 构建局部计算图 -> 反传并释放段内激活与检查点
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

    return loss_val, RunMetrics(
        strategy="sqrt_segment",
        num_layers=L,
        segment_size=k,
        loss=loss_val,
        peak_elements=tracker.peak_elements,
        live_elements_after=tracker.live_elements,
        forward_flops=tracker.forward_flops,
        recompute_flops=tracker.recompute_flops,
        backward_flops=tracker.backward_flops,
        total_flops=tracker.total_flops,
    )
```

任务四：运行完整测试集并开展控制变量实验。进入 `code/` 目录执行两条命令，分别观察基准统计表与 7 项测试的详细实测数值：

```bash
cd code
python3 micrograd_ckpt.py
python3 test.py
```

读者在理解现有实现后，可尝试将 `run_sqrt_checkpoint_step` 中的 `segment_size` 依次修改为 1、2、4、8 与 16，观察峰值显存与总 FLOPs 如何随之移动，亲手验证 $K = \sqrt{L}$ 恰好位于最接近理论最优显存点的波谷附近。

## 实测基准、深度扩展与正确性验证

在批大小 $B = 8$、模型维度 $D = 16$、隐藏宽度 $H = 32$、类别数 $C = 8$、网络深度 $L = 16$ 的默认基准下，直接运行 `python3 micrograd_ckpt.py` 可获得三种策略的精确量化指标，汇总如下表所示。

| 执行策略 | 峰值激活元素数 | 相对标准显存 | 显存降幅 | 前向 FLOPs | 重算 FLOPs | 反向 FLOPs | 总计算倍率 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 标准反向传播（`standard`） | 12608 | 100.0% | 0.0% | 287040 | 0 | 564736 | 1.000 倍 |
| 分段检查点（`sqrt_segment`，K=4） | 3616 | 28.7% | 71.3% | 287040 | 284672 | 564736 | 1.334 倍 |
| 全层重算（`full_recompute`） | 904 | 7.2% | 92.8% | 287040 | 2419712 | 564736 | 3.841 倍 |

表中数据完整印证了前文的理论推演。第一，三种策略的前向运算量（287040 FLOPs）与反向运算量（564736 FLOPs）逐位一致，差异全部来自重算阶段。第二，每 $\sqrt{L}$ 层分段检查点仅增加了 284672 FLOPs（恰好等于 16 个残差块各自 17792 FLOPs 的单次重算，不含未进入分段的顶层分类头），使总计算量从 851776 FLOPs 上升至 1136448 FLOPs（仅增加 33.4%），却把峰值活跃激活元素数从 12608 压缩到 3616，显存降幅高达 71.3%，实现约 3.49 倍的显存压缩。第三，全层重算将峰值活跃激活进一步压低到 904 个元素（显存降幅 92.8%，压缩 13.95 倍），但重算 FLOPs 飙升至 2419712（等于 136 次残差块前向），令总计算倍率放大到 3.841 倍。

为了更清楚地揭示网络深度增加时的渐近扩展规律，实验进一步在 $L \in \{4, 9, 16, 25\}$ 四个深度上扫描三种策略的峰值激活与计算倍率，完整实测结果见下表。

| 网络深度 L（段长 K） | 标准峰值元素 | 分段峰值元素（降幅 / 计算倍率） | 全层重算峰值元素（降幅 / 计算倍率） |
| --- | --- | --- | --- |
| L = 4（K = 2） | 3296 | 1808（降 45.1% / 1.327 倍） | 904（降 72.6% / 1.818 倍） |
| L = 9（K = 3） | 7176 | 2712（降 62.2% / 1.332 倍） | 904（降 87.4% / 2.662 倍） |
| L = 16（K = 4） | 12608 | 3616（降 71.3% / 1.334 倍） | 904（降 92.8% / 3.841 倍） |
| L = 25（K = 5） | 19592 | 4520（降 76.9% / 1.335 倍） | 904（降 95.4% / 5.356 倍） |

从表中可以直接读出三条极具美感的封闭规律：标准反向传播严格遵循 $776L + 192$ 的线性增长；分段检查点在 $K = \sqrt{L}$ 时精确服从 $904\sqrt{L}$（依次为 1808、2712、3616、4520），且计算倍率始终稳稳收敛在 1.33 倍附近，显存降幅则随深度加深从 45.1% 持续扩大至 76.9%；全层重算的峰值显存严格锁定在常数 904，但计算倍率从 1.818 倍急剧攀升至 5.356 倍。下图将 16 层帕累托前沿与多深度渐近曲线并排展示，清晰凸显出 $\sqrt{L}$ 分段检查点作为深层训练推荐平衡点的工程优势。

![三种策略在 16 层残差网络上的显存与计算量帕累托前沿（左）以及深度从 4 层扩展至 25 层时的峰值激活显存增长规律对比（右）。](fig/pareto_tradeoff.svg){width=94%}

在正确性与鲁棒性方面，运行 `python3 test.py` 将依次通过全部 7 项自动化校验，典型输出指标如下。第一项 `test_1_tensor_ops_and_broadcast_backward` 对三维广播表达式进行中心有限差分校验，最大绝对梯度误差仅 6.81e-11。第二项 `test_2_matmul_layernorm_softmax_ce_gradcheck` 联合检验 2 层残差块与 Softmax 交叉熵的全部 15 个输入与参数张量，最大有限差分误差 2.68e-10，同时验证反向结束后活跃激活精确归零。第三项 `test_3_diamond_dag_shared_node_no_double_visit` 构造包含 10 个节点的多分支菱形计算图，断言拓扑序列无重复、每个节点 `_backward` 恰好调用 1 次，有限差分误差 7.57e-09。第四项 `test_4_deep_residual_mlp_checkpoint_grad_identity` 在 16 层残差网络上逐元素比对三种策略对输入与全部 98 个参数张量的梯度，结果不仅远小于 1e-11 阈值，更达到逐位精确相等（0.00e+00）。第五项 `test_5_memory_flops_tradeoff_and_scaling` 自动断言 16 层显存降幅超过 60%（实测 71.3%）、计算倍率落在预期区间且 4 至 25 层缩放符合理论复杂度。第六项 `test_6_edge_cases_non_divisible_segments_and_training` 验证非整除分段（$L = 10, K = 3$ 划分为 3、3、3、1 四段）、`no_grad` 零构图以及 5 步随机梯度下降（SGD）训练中损失由 2.2209 同步下降至 0.5263（两种策略损失轨迹差 0.00e+00）。第七项 `test_7_verbatim_code_consistency` 校验实验指南与幻灯片中的核心 Python 代码段与源码原文一致。

## 拓展挑战与评分细则

完成基础实验并全量通过 `code/test.py` 后，有余力的读者可以尝试以下三项进阶拓展，把微张量引擎进一步推近真实深度学习训练框架的工程形态。

第一项拓展是实现递归二项式检查点算法（Revolve / Treeverse 调度）。本实验采用均匀分段 $\sqrt{L}$ 策略，假定每层计算量与激活大小相同且仅做单级重算。当显存预算被严格限定为至多保存 $c$ 个检查点（例如 $c = 3$ 而 $L = 25$）时，可以运用动态规划求解二项式最优检查点位置，在固定显存预算下最小化总重算次数，并将该策略接入 `benchmark_strategies` 绘制新的帕累托点。

第二项拓展是为随机算子引入确定性随机数状态保存与恢复（RNG State Preservation）。真实 Transformer 训练中的 Dropout 算子具有随机性：若在检查点前向阶段与反向重算阶段生成了不同的随机掩码，重算得到的局部计算图将与原始前向不一致，导致梯度出现系统性偏差。读者可以在 `Tensor` 中实现 `dropout(p, rng)` 算子，并在分段检查点处保存与恢复 `rng.getstate()`，通过梯度一致性测试验证带随机性的网络仍能实现 0.00e+00 误差重算。

第三项拓展是实现选择性激活重计算（Selective Activation Recomputation，参考 Megatron-LM 实践）。观察单层残差块的 776 个保存元素可以发现，层归一化与 ReLU 算子计算量极小（合占单层前向 FLOPs 不足 5%）却贡献了大量激活缓存，而矩阵乘法计算量占比高达 92%。读者可以改造算子缓存策略，在反向时仅重算低算力开销的非线性与归一化算子，而保留矩阵乘法输入激活，量化对比选择性重算在帕累托曲线上的新突破。

本实验满分 100 分，具体考核维度与验收标准见下表。

| 评分维度 | 分值 | 核心验收标准 |
| --- | --- | --- |
| 基础算子与广播梯度规约 | 20 分 | 正确实现加、减、乘、矩阵乘法及广播规约，`test_1` 与 `test_2` 有限差分误差小于 1e-6 |
| DAG 拓扑排序与防重访机制 | 15 分 | 菱形共享图每个节点仅执行 1 次反传且梯度严格累加，通过 `test_3` 全部断言 |
| 引用计数显存与 FLOPs 追踪 | 15 分 | 精确区分参数与激活、记录各阶段 FLOPs，反向结束后活跃激活归零无泄漏 |
| 分段与全层检查点调度实现 | 30 分 | 16 层残差网络三种策略全部 98 个参数梯度差小于 1e-11，`sqrt_segment` 显存降幅不低于 60%，支持非整除分段 |
| 基准分析、训练一致性与代码规范 | 20 分 | 定量阐释 $O(L)$、$O(\sqrt{L})$、$O(1)$ 缩放与帕累托权衡，通过全部 7 项测试且代码零外部依赖 |
