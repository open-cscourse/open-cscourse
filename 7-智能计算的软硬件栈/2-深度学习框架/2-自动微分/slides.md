# 自动微分

## 求导方法的排除与自动微分原理

<!-- 大纲 求导方法与自动微分原理 -->

![](fig/diff_methods.svg){width=64%}

手动求导难以随十亿参数模型结构演化同步维护，数值有限差分受制于截断误差与舍入抵消误差的冲突且需要 $O(n)$ 遍前向求值，符号微分在多层复合处易触发公共子式指数膨胀。自动微分将单次运行轨迹展开为有向无环计算图，逐算子套用精确局部导数并直接复用前向浮点数值，同时兼顾机器精度、常数倍复杂度与宿主语言控制流。

## 前向模式与单列雅可比向量积传播

<!-- 大纲 前向模式与反向模式分工 -->

![](fig/forward_jvp.svg){width=64%}

设映射 $f: \mathbb{R}^n \to \mathbb{R}^m$ 的雅可比矩阵为 $J_f(x) \in \mathbb{R}^{m \times n}$。前向模式顺着数据流方向在算出各节点原值的同时推进切向导数，单次遍历直接产出单列雅可比向量积 $J_f(x) d$ 且仅占 $O(1)$ 附加存储，但求取全部 $n$ 维输入参数的偏导数必须重复运行 $n$ 遍前向遍历。

## 对偶数实现前向切向导数同步求值

::: {.并排 left=55%}
```python
class Dual:
    """对偶数 (val, dot)，同时携带节点数值与沿指定输入方向的切向导数。"""

    def __init__(self, val, dot=0.0):
        self.val = float(val)
        self.dot = float(dot)

    def __add__(self, other):
        other = other if isinstance(other, Dual) else Dual(other)
        return Dual(self.val + other.val, self.dot + other.dot)

    def __mul__(self, other):
        other = other if isinstance(other, Dual) else Dual(other)
        return Dual(self.val * other.val, self.dot * other.val + self.val * other.dot)
```

`Dual` 将节点数值与切向导数封装为二元数对 $(v, \dot{v})$，利用无穷小幂次 $\varepsilon^2 = 0$ 的代数规则重载加减乘运算。

对 $y = \ln x_1 + x_1 x_2 - \sin x_2$ 在 $(2, 5)$ 处注入切向种子 $(1, 0)$，单趟前向求值即可读出 $\dot{y} = 5.5$，中间节点用完即弃而无需留存历史激活。
:::

## 反向模式与整行向量雅可比乘积回传

![](fig/reverse_vjp.svg){width=64%}

反向模式先在前向阶段驻留中间数值与依赖边，再从输出种子出发逆向回传伴随灵敏度并在分叉节点汇总各支路贡献，单次反向算出整行向量雅可比乘积 $u^\top J_f(x)$。神经网络训练满足标量损失 $m = 1 \ll n$，一遍前向加一遍反向即可在约三倍前向算力内求齐全部千亿参数的精确梯度。

## 张量级矩阵乘法与广播归约对偶规则

<!-- 大纲 张量反向规则与数值稳定 -->

![](fig/matmul_bcast_vjp.svg){width=64%}

框架以整块高维张量作为图节点定义闭式局部 VJP，避开物化高达 TB 级的显式雅可比矩阵。矩阵乘法 $C = A B$ 的反向规则 $\bar{A} = \bar{C} B^\top$ 与 $\bar{B} = A^\top \bar{C}$ 配合零拷贝转置直接复用底层矩阵乘核函数；前向零步长广播扇出与反向沿广播轴求和归约严格互为对偶。

## 矩阵乘法与广播偏置的局部反向实现

::: {.并排 left=55%}
```python
def matmul_vjp(a, b, grad_c):
    """矩阵乘法 C = A @ B 的反向规则，返回对 A 与 B 的梯度。"""
    grad_a = matmul(grad_c, transpose(b))
    grad_b = matmul(transpose(a), grad_c)
    return grad_a, grad_b
```

```python
def broadcast_bias_vjp(grad_y):
    """广播偏置加法的反向规则，沿批维度求和归约回 (1, H)。"""
    cols = len(grad_y[0])
    return [sum(grad_y[i][j] for i in range(len(grad_y))) for j in range(cols)]
```

任何张量的伴随梯度与原输入张量形状逐维相等，`matmul_vjp` 需读取前向驻留的激活 `a` 与权重 `b` 完成两次伴随矩阵乘。

`broadcast_bias_vjp` 将批维度各样本梯度累加折叠回单行偏置形状，与步长 $10^{-6}$ 中心有限差分核验的最大偏差仅 $1.69 \times 10^{-9}$。
:::

## Softmax 交叉熵的浮点溢出与联合化简

![](fig/softmax_lse.svg){width=64%}

将 Softmax 与对数交叉熵拆为独立算子时，单精度下原始得分超过 $89$ 即触发指数上溢产出 NaN，预测概率趋近于零时对数局部导数 $-1 / p_t$ 也会剧烈发散。前向减去最大得分将指数自变量压入非正区间并保证分母不小于 $1$，反向联合求导精确约去分母奇点，化简为有界梯度 $p_i - y_i \in [-1, 1]$。

## 稳定联合梯度与可微反向高阶求导实现

::: {.并排 left=55%}
```python
def stable_softmax_cross_entropy(logits, target_idx):
    """利用最大值平移技巧计算稳定的 Softmax 交叉熵损失及其对数几率梯度。"""
    m = max(logits)
    shifted = [z - m for z in logits]
    exps = [math.exp(z) for z in shifted]
    denom = sum(exps)
    probs = [e / denom for e in exps]
    loss = -shifted[target_idx] + math.log(denom)
    grad = [p - (1.0 if i == target_idx else 0.0) for i, p in enumerate(probs)]
    return loss, grad
```

面对极端输入 $(1000.0, 1001.0, 999.0)$，朴素求指数当场溢出，`stable_softmax_cross_entropy` 平移后稳健产出损失约 $0.4076$ 与有界梯度。

融合自定义 VJP 同时能省去片外大尺寸中间矩阵存储；而将一阶反向过程同样记录为可微算子图，即可再次自动微分求取二阶导数与海森向量积。
:::

## 自动微分实现路线与逆拓扑梯度累加

<!-- 大纲 逆拓扑遍历与激活重计算 -->

![](fig/tape_topo.svg){width=64%}

算子重载动态磁带随宿主语言即时录图而易于交互调试，源码变换在编译期合成反向函数而利于整图静态优化。无论何种路线，面对残差连接形成的多分支菱形图，反向引擎均须先做后序拓扑排序再按逆拓扑序执行 `+=` 梯度累加，在线性时间 $O(V + E)$ 内杜绝梯度覆盖与 $O(2^D)$ 重复递归。

## 后序拓扑排序反向遍历与高阶图构造

::: {.并排 left=55%}
```python
    def backward(self):
        """按逆拓扑顺序遍历计算图，对每个多分支节点执行梯度累加。"""
        topo = []
        visited = set()

        def dfs(node):
            if node in visited:
                return
            visited.add(node)
            for p in node.parents:
                dfs(p)
            topo.append(node)

        dfs(self)
        for node in topo:
            node.grad = 0.0
        self.grad = 1.0
        for node in reversed(topo):
            if node.local_vjp is not None:
                grads = node.local_vjp(node.grad)
                for p, pg in zip(node.parents, grads):
                    p.grad += pg
```

```python
def grad_graph(out, target):
    """构造从输出 out 到目标节点 target 的符号化反向计算图节点。"""
    topo = []
    visited = set()

    def dfs(node):
        if node in visited:
            return
        visited.add(node)
        for p in node.parents:
            dfs(p)
        topo.append(node)

    dfs(out)
    adjoints = {out: DiffNode(1.0)}
    for node in reversed(topo):
        if node not in adjoints or node.make_grads is None:
            continue
        g = adjoints[node]
        for p, pg in zip(node.parents, node.make_grads(g)):
            adjoints[p] = adjoints[p] + pg if p in adjoints else pg
    return adjoints[target]
```

`backward` 对数值梯度执行 `+=` 累加并配合底层存储版本号拦截非法原地修改；`grad_graph` 将伴随运算本身记录为 `DiffNode` 子图以支撑高阶求导。
:::

## 前向激活显存瓶颈与分段检查点重计算

![](fig/checkpoint.svg){width=64%}

反向模式须将各层前向中间激活留存至反向节点消费完毕，峰值激活显存随深度 $L$ 呈 $O(L)$ 线性增长。分段检查点策略仅在长度为 $k$ 的区段入口驻留检查点并在反向进入该区段时局部重跑前向，取 $k \approx \sqrt{L}$ 可将峰值激活显存压缩至 $2\sqrt{L} = O(\sqrt{L})$，单步总计算量增幅不超过约三分之一。

## 分段检查点定量账本与向计算图演进

::: {.并排 left=55%}
```python
def checkpoint_cost(num_layers, segment_len):
    """估算 L 层串行网络在分段检查点策略下的峰值激活数与前向计算总次数。"""
    checkpoints = math.ceil(num_layers / segment_len)
    peak_activations = checkpoints + segment_len
    total_forward_layers = num_layers + (num_layers - checkpoints)
    return peak_activations, total_forward_layers
```

对 $L = 64$ 层串行网络取最优段长 $k = 8$，`checkpoint_cost` 算出峰值激活缓存由 64 层降至 16 层（缩减 $75\%$），仅额外重算 56 层前向。

把自动微分幕后记账的计算图进一步提升为一等系统表示，便引出 7.2.3 命令式动态执行与声明式整图编译捕获的核心演进脉络。
:::
